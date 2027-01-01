import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:roost_app/config.dart';
import 'package:roost_app/models/publication_violation.dart';
import 'package:roost_app/models/presigned_upload.dart';
import 'package:roost_app/services/api_error_reporting.dart';
import 'package:roost_app/services/auth_service.dart';

class ApiException implements Exception {
  final String message;

  /// HTTP status of the failed response, or null when the failure happened
  /// before one arrived (no connection, timeout, unreadable success body).
  /// Branch on this rather than searching [message] for text.
  final int? statusCode;

  /// What the backend says must be fixed before a listing can be published.
  /// Empty for every other error.
  final List<PublicationViolation> violations;

  ApiException(this.message, {this.statusCode, this.violations = const []});
  @override
  String toString() => message;
}

extension ExceptionFormatting on Object {
  String toUserMessage(
      [String fallback = 'Something went wrong. Please try again.']) {
    final str = toString().trim();
    if (str.isEmpty) return fallback;
    final cleaned = str
        .replaceAll(
            RegExp(r'^(Exception|ApiException|FormatException):\s*'), '')
        .trim();
    if (cleaned.contains('Instance of') || cleaned.isEmpty) {
      return fallback;
    }
    return cleaned;
  }
}

class ApiService {
  static const Duration _timeoutDuration = Duration(seconds: 10);

  /// The HTTP client every request in this class goes through.
  ///
  /// Production code never touches this -- it's left at the default real
  /// [http.Client]. Tests override it with a `MockClient` from
  /// `package:http/testing.dart` (already part of the `http` package, no
  /// extra dependency needed) to stub responses instead of hitting a real
  /// network, e.g.:
  /// ```dart
  /// ApiService.client = MockClient((request) async {
  ///   return http.Response(jsonEncode({'items': []}), 200);
  /// });
  /// ```
  /// Reset it (`ApiService.client = http.Client();`) in `tearDown` so one
  /// test's stub can't leak into the next.
  @visibleForTesting
  static http.Client client = http.Client();

  static Future<Map<String, String>> _getHeaders() async {
    final token = await AuthService.getToken();
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  /// Sends a request and turns the response into a value.
  ///
  /// [handle] turns a response into the caller's result and throws on
  /// failure; it defaults to [_handleResponse] (JSON). [timeout] is longer
  /// for callers that move a large body. [method] and [endpoint] name the call
  /// in crash reports; see [ApiErrorReporting] for what is and is not reported.
  static Future<dynamic> _safeRequest(
    Future<http.Response> Function() request, {
    required String method,
    required String endpoint,
    dynamic Function(http.Response) handle = _handleResponse,
    Duration timeout = _timeoutDuration,
  }) async {
    try {
      final response = await request().timeout(timeout);
      if (response.statusCode == 401) {
        final refreshed = await AuthService.refreshToken();
        if (refreshed) {
          final retryResponse = await request().timeout(timeout);
          return handle(retryResponse);
        }
      }
      return handle(response);
    } on SocketException {
      ApiErrorReporting.noteConnectivityProblem(method, endpoint, 'offline');
      throw ApiException('No internet connection');
    } on TimeoutException {
      ApiErrorReporting.noteConnectivityProblem(method, endpoint, 'timeout');
      throw ApiException('Request timed out. Please try again.');
    } catch (e, stack) {
      if (e is ApiException) {
        ApiErrorReporting.reportServerError(
            method, endpoint, e.statusCode, stack);
        rethrow;
      }
      debugPrint('ApiService unexpected error: $e');
      ApiErrorReporting.reportUnexpected(method, endpoint, e, stack);
      throw ApiException('Something went wrong. Please try again.');
    }
  }

  static Future<dynamic> get(String endpoint) async {
    return _safeRequest(() async {
      final headers = await _getHeaders();
      return client.get(Uri.parse('${AppConfig.baseUrl}$endpoint'),
          headers: headers);
    }, method: 'GET', endpoint: endpoint);
  }

  /// GETs a binary response, such as a stored document, with the signed-in
  /// token. Failures throw the same [ApiException]s as the JSON calls.
  ///
  /// The timeout is longer than for JSON because a document can be several MB.
  static Future<Uint8List> getBytes(String endpoint) async {
    final result = await _safeRequest(
      () async {
        final headers = await _getHeaders();
        headers.remove('Content-Type');
        return client.get(Uri.parse('${AppConfig.baseUrl}$endpoint'),
            headers: headers);
      },
      method: 'GET',
      endpoint: endpoint,
      timeout: const Duration(seconds: 30),
      handle: (response) {
        if (response.statusCode >= 200 && response.statusCode < 300) {
          return response.bodyBytes;
        }
        return _handleResponse(response);
      },
    );
    return result as Uint8List;
  }

  /// POSTs one file as multipart form data, with the signed-in token, and
  /// returns the decoded JSON reply. Failures throw the same [ApiException]s as
  /// the JSON calls.
  ///
  /// [fileField] names the part that carries [bytes]; [fields] are sent as
  /// ordinary form fields next to it. The timeout is longer than for JSON
  /// because a document can be several MB.
  static Future<dynamic> postMultipart(
    String endpoint, {
    required String fileField,
    required Uint8List bytes,
    required String fileName,
    Map<String, String> fields = const {},
  }) async {
    return _safeRequest(
      () async {
        final headers = await _getHeaders();
        // The multipart body sets its own Content-Type, with the boundary.
        headers.remove('Content-Type');
        // A multipart body can be sent only once, so every attempt, including
        // the retry after a token refresh, builds its own request.
        final request = http.MultipartRequest(
            'POST', Uri.parse('${AppConfig.baseUrl}$endpoint'))
          ..headers.addAll(headers)
          ..fields.addAll(fields)
          ..files.add(
              http.MultipartFile.fromBytes(fileField, bytes, filename: fileName));
        return http.Response.fromStream(await client.send(request));
      },
      method: 'POST',
      endpoint: endpoint,
      timeout: const Duration(seconds: 45),
    );
  }

  static Future<dynamic> post(String endpoint,
      [Map<String, dynamic>? body]) async {
    return _safeRequest(() async {
      final headers = await _getHeaders();
      return client.post(
        Uri.parse('${AppConfig.baseUrl}$endpoint'),
        headers: headers,
        body: body != null ? jsonEncode(body) : null,
      );
    }, method: 'POST', endpoint: endpoint);
  }

  static Future<dynamic> put(String endpoint, Map<String, dynamic> body) async {
    return _safeRequest(() async {
      final headers = await _getHeaders();
      return client.put(
        Uri.parse('${AppConfig.baseUrl}$endpoint'),
        headers: headers,
        body: jsonEncode(body),
      );
    }, method: 'PUT', endpoint: endpoint);
  }

  static Future<dynamic> patch(
      String endpoint, Map<String, dynamic> body) async {
    return _safeRequest(() async {
      final headers = await _getHeaders();
      return client.patch(
        Uri.parse('${AppConfig.baseUrl}$endpoint'),
        headers: headers,
        body: jsonEncode(body),
      );
    }, method: 'PATCH', endpoint: endpoint);
  }

  /// DELETEs [endpoint]. Pass [signOutOnRefusal] as false for a request that
  /// is part of signing out: a 401 is then only thrown to the caller.
  static Future<dynamic> delete(
    String endpoint, {
    bool signOutOnRefusal = true,
    Map<String, String> extraHeaders = const {},
  }) async {
    return _safeRequest(
      () async {
        final headers = await _getHeaders();
        return client.delete(
          Uri.parse('${AppConfig.baseUrl}$endpoint'),
          headers: {...headers, ...extraHeaders},
        );
      },
      method: 'DELETE',
      endpoint: endpoint,
      handle: (response) {
        if (response.statusCode == 401 && !signOutOnRefusal) {
          throw ApiException('Session expired.', statusCode: 401);
        }
        return _handleResponse(response);
      },
    );
  }

  // ── Presigned upload helpers ─────────────────────────────────────────

  /// Requests a short-lived presigned PUT URL from the backend for a
  /// direct client-to-R2 upload, bypassing the application server entirely.
  ///
  /// [type] must be `'photo'` or `'video'`. [sizeBytes] is the exact length of
  /// the body the PUT will send: the URL is signed for it, and the backend
  /// refuses files over the limit for their type (HTTP 413). [contentType] is the MIME type the
  /// PUT will carry; the URL is signed for it, so it must match the
  /// `Content-Type` header of the upload. Omit it for the default (JPEG for
  /// photos, MP4 for videos); an iPhone's QuickTime video must say
  /// `'video/quicktime'`. Returns a [PresignedUpload]
  /// containing the presigned upload URL, the permanent public URL, and
  /// the R2 object key.
  ///
  /// Throws [ApiException] if the request fails (auth, validation, or
  /// server error).
  static Future<PresignedUpload> requestPresignedUpload(
    String type, {
    required int sizeBytes,
    String? contentHash,
    String? contentType,
  }) async {
    final body = <String, String>{'type': type, 'sizeBytes': '$sizeBytes'};
    if (contentHash != null) body['contentHash'] = contentHash;
    if (contentType != null) body['contentType'] = contentType;
    final response = await post('/api/properties/presign-upload', body);
    return PresignedUpload.fromJson(response as Map<String, dynamic>);
  }

  /// Records a completed direct upload in the content-hash index so future
  /// identical files can be short-circuited at the presign step.
  ///
  /// Called after a successful PUT to R2. Fire-and-forget — failures are
  /// logged but do not block the user flow (dedup is a best-effort
  /// optimization, not a correctness requirement).
  static Future<void> confirmUpload({
    required String contentHash,
    required String publicUrl,
    required String key,
    required String contentType,
    required int sizeBytes,
  }) async {
    try {
      await post('/api/properties/confirm-upload', {
        'contentHash': contentHash,
        'publicUrl': publicUrl,
        'key': key,
        'contentType': contentType,
        'sizeBytes': sizeBytes.toString(),
      });
    } catch (e) {
      // Best-effort — dedup index miss just means a future re-upload,
      // which is harmless. Don't interrupt the user flow.
      debugPrint('confirm-upload failed (non-fatal): $e');
    }
  }

  static dynamic _handleResponse(http.Response response) {
    final status = response.statusCode;
    if (status >= 200 && status < 300) {
      if (response.body.isNotEmpty) {
        return jsonDecode(response.body);
      }
      return null;
    }
    if (status == 401) {
      AuthService.logout();
      throw ApiException('Session expired. Please sign in again.',
          statusCode: status);
    }
    if (status == 429) {
      final retryAfter = response.headers['retry-after'];
      final seconds = retryAfter != null ? int.tryParse(retryAfter) : null;
      final message = seconds != null && seconds > 0
          ? 'Too many requests. Please wait $seconds seconds and try again.'
          : 'Too many requests. Please wait a moment and try again.';
      throw ApiException(message, statusCode: status);
    }
    final fallback = status == 403
        ? 'You do not have permission to perform this action.'
        : 'Request failed with status: $status';
    throw ApiException(
      _errorMessage(response.body, fallback),
      statusCode: status,
      violations: _publicationViolations(response.body),
    );
  }

  /// Reads the structured `violations` list the backend adds when a listing
  /// fails its publication rules. It is absent on every other error, so those
  /// yield an empty list. A malformed entry is a contract break and is
  /// deliberately not defaulted away.
  static List<PublicationViolation> _publicationViolations(String body) {
    Object? decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      return const [];
    }
    if (decoded is! Map) return const [];
    final raw = decoded['violations'];
    if (raw is! List) return const [];
    return raw
        .map((v) =>
            PublicationViolation.fromJson(Map<String, dynamic>.from(v as Map)))
        .toList(growable: false);
  }

  /// Extracts the user-facing message from an error response body.
  ///
  /// The backend reports every deliberate error as `{"error": "..."}` (see
  /// GlobalExceptionHandler); Spring's own error JSON may use `"message"`.
  /// Anything else -- an HTML page from a proxy, plain text, malformed or
  /// unexpectedly shaped JSON -- is infrastructure noise rather than
  /// something to show a user, so it yields [fallback] and the raw body is
  /// logged for diagnosis instead.
  static String _errorMessage(String body, String fallback) {
    Object? decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      if (body.isNotEmpty) {
        final preview =
            body.length > 200 ? '${body.substring(0, 200)}...' : body;
        debugPrint('Unparseable error body: $preview');
      }
      return fallback;
    }
    if (decoded is Map) {
      for (final key in const ['error', 'message']) {
        final value = decoded[key];
        if (value is String && value.trim().isNotEmpty) return value;
      }
    }
    return fallback;
  }
}
