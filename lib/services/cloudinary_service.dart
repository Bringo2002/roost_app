import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:roost_app/config.dart';
import 'package:roost_app/services/api_error_reporting.dart';

/// Thrown by [CloudinaryService.uploadImageOrThrow] when neither Cloudinary nor
/// the backend stored the file.
class ImageUploadException implements Exception {
  /// Creates the exception.
  const ImageUploadException();

  @override
  String toString() => 'ImageUploadException: the image could not be uploaded';
}

/// Helper service for uploading photos and files directly to Cloudinary or backend.
class CloudinaryService {
  CloudinaryService._();

  // Cloudinary upload preset and cloud name configured from user console
  static const String _cloudName = 'roost-media';
  static const String _uploadPreset = 'Roost_avatars';

  /// Uploads binary file bytes to Cloudinary unsigned preset and returns the secure URL.
  /// Falls back to backend upload endpoint if Cloudinary is unreachable or fails.
  static Future<String?> uploadImage(Uint8List bytes, {String fileName = 'upload.jpg'}) async {
    try {
      final uri = Uri.parse('https://api.cloudinary.com/v1_1/$_cloudName/image/upload');
      final request = http.MultipartRequest('POST', uri)
        ..fields['upload_preset'] = _uploadPreset
        ..files.add(http.MultipartFile.fromBytes('file', bytes, filename: fileName));

      final response = await request.send().timeout(const Duration(seconds: 15));
      if (response.statusCode == 200 || response.statusCode == 201) {
        final resBody = await response.stream.bytesToString();
        final data = jsonDecode(resBody);
        return data['secure_url'] as String?;
      }
      // Not a success: a wrong preset or an outage. The backend fallback below
      // hides it from the user, so this is the only place it shows up.
      ApiErrorReporting.reportExternalStatus(
        'POST',
        '/cloudinary/upload',
        'HTTP ${response.statusCode}',
        StackTrace.current,
      );
    } catch (e, stack) {
      ApiErrorReporting.reportCaught('POST', '/cloudinary/upload', e, stack);
      // Cloudinary fallback: if unsigned preset is unavailable, post to backend api
      debugPrint('CloudinaryService: direct Cloudinary upload failed, falling back to backend: $e');
    }

    // Backend endpoint fallback
    try {
      final backendUri = Uri.parse('${AppConfig.baseUrl}/api/upload');
      final req = http.MultipartRequest('POST', backendUri)
        ..files.add(http.MultipartFile.fromBytes('file', bytes, filename: fileName));

      final res = await req.send().timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        final body = await res.stream.bytesToString();
        final data = jsonDecode(body);
        return data['url'] as String?;
      }
      ApiErrorReporting.reportServerError(
        'POST',
        '/api/upload',
        res.statusCode,
        StackTrace.current,
      );
    } catch (e, stack) {
      ApiErrorReporting.reportCaught('POST', '/api/upload', e, stack);
      debugPrint('CloudinaryService: backend upload fallback also failed: $e');
    }

    return null;
  }

  /// Like [uploadImage], but a failed upload throws [ImageUploadException]
  /// instead of returning null, for screens that must tell the user a file did
  /// not upload.
  static Future<String> uploadImageOrThrow(Uint8List bytes,
      {String fileName = 'upload.jpg'}) async {
    final url = await uploadImage(bytes, fileName: fileName);
    if (url == null) {
      throw const ImageUploadException();
    }
    return url;
  }
}
