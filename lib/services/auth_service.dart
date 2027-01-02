import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:jwt_decoder/jwt_decoder.dart';
import 'package:roost_app/config.dart';
import 'package:roost_app/services/api_error_reporting.dart';
import 'package:roost_app/services/chat_outbox.dart';
import 'package:roost_app/services/crash_reporter.dart';
import 'package:roost_app/services/push_notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthResult {
  final bool success;
  final String? error;

  /// True only when this call created a brand-new account (email signup,
  /// or Google/Apple sign-in on a first-time user). Lets the caller route
  /// to onboarding instead of home.
  final bool isNewUser;

  AuthResult({required this.success, this.error, this.isNewUser = false});
}

class AuthService {
  static final String baseUrl = '${AppConfig.baseUrl}/api/auth';
  static const String _tokenKey = 'jwt_token';
  static const FlutterSecureStorage _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: true),
  );

  static Future<AuthResult> signup(
    String name,
    String email,
    String password,
  ) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/signup'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'name': name,
              'email': email,
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        await _saveToken(data['token']);
        // The signup endpoint only ever creates an account, so a 200 here
        // is always a new user (the response carries no isNewUser flag).
        return AuthResult(success: true, isNewUser: true);
      }

      ApiErrorReporting.reportServerError(
        'POST',
        '/api/auth/signup',
        response.statusCode,
        StackTrace.current,
      );

      // Try to extract error message from response
      String errorMsg = 'Signup failed (${response.statusCode})';
      try {
        final body = jsonDecode(response.body);
        if (body['error'] != null) {
          errorMsg = body['error'];
        } else if (body['message'] != null) {
          errorMsg = body['message'];
        }
      } catch (e) {
        debugPrint('Signup: could not parse error body: $e');
      }
      return AuthResult(success: false, error: errorMsg);
    } on SocketException catch (e, stack) {
      ApiErrorReporting.reportCaught(
        'POST',
        '/api/auth/signup',
        e,
        stack,
      );
      return AuthResult(
        success: false,
        error: 'Cannot reach server. Check your internet connection.',
      );
    } on http.ClientException catch (e, stack) {
      ApiErrorReporting.reportCaught(
        'POST',
        '/api/auth/signup',
        e,
        stack,
      );
      return AuthResult(
        success: false,
        error: 'Connection error. The server may be down.',
      );
    } catch (e, stack) {
      ApiErrorReporting.reportCaught(
        'POST',
        '/api/auth/signup',
        e,
        stack,
      );
      if (e.toString().contains('TimeoutException')) {
        return AuthResult(
          success: false,
          error: 'Request timed out. Please try again.',
        );
      }
      return AuthResult(success: false, error: 'Unexpected error: $e');
    }
  }

  static Future<AuthResult> login(String email, String password) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/login'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'email': email, 'password': password}),
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        await _saveToken(data['token']);
        return AuthResult(success: true);
      }

      ApiErrorReporting.reportServerError(
        'POST',
        '/api/auth/login',
        response.statusCode,
        StackTrace.current,
      );

      String errorMsg = 'Login failed (${response.statusCode})';
      try {
        final body = jsonDecode(response.body);
        if (body['error'] != null) {
          errorMsg = body['error'];
        } else if (body['message'] != null) {
          errorMsg = body['message'];
        }
      } catch (e) {
        debugPrint('Login: could not parse error body: $e');
      }
      return AuthResult(success: false, error: errorMsg);
    } on SocketException catch (e, stack) {
      ApiErrorReporting.reportCaught(
        'POST',
        '/api/auth/login',
        e,
        stack,
      );
      return AuthResult(
        success: false,
        error: 'Cannot reach server. Check your internet connection.',
      );
    } on http.ClientException catch (e, stack) {
      ApiErrorReporting.reportCaught(
        'POST',
        '/api/auth/login',
        e,
        stack,
      );
      return AuthResult(
        success: false,
        error: 'Connection error. The server may be down.',
      );
    } catch (e, stack) {
      ApiErrorReporting.reportCaught(
        'POST',
        '/api/auth/login',
        e,
        stack,
      );
      if (e.toString().contains('TimeoutException')) {
        return AuthResult(
          success: false,
          error: 'Request timed out. Please try again.',
        );
      }
      return AuthResult(success: false, error: 'Unexpected error: $e');
    }
  }

  static bool _googleSignInReady = false;

  /// The "Web client" OAuth client ID from google-services.json
  /// (client_type: 3) -- NOT the Android client ID (client_type: 1).
  /// On Android, google_sign_in v7's authenticate() will only populate
  /// authentication.idToken if this is passed to initialize(); without
  /// it, the account picker still works (the user can select an
  /// account), but the returned idToken is silently null, which is
  /// exactly what was showing up as "Google sign-in did not return a
  /// token" -- there was never a token to return, since nothing told
  /// the plugin which audience to mint one for.
  static const String _googleServerClientId =
      '1085731102031-c9285g1rff9qcm67tcep7ie0146ple5u.apps.googleusercontent.com';

  /// GoogleSignIn.instance.initialize() must be called exactly once
  /// before any other GoogleSignIn method -- this guard makes repeated
  /// calls to signInWithGoogle() safe without re-initializing.
  static Future<void> _ensureGoogleSignInReady() async {
    if (_googleSignInReady) return;
    await GoogleSignIn.instance.initialize(
      serverClientId: _googleServerClientId,
    );
    _googleSignInReady = true;
  }

  /// Signs in (or signs up) with Google. Every account -- new or
  /// existing -- starts as a plain browsing (TENANT) account; there's
  /// no role to pass in at this point. Someone becomes a landlord later,
  /// explicitly, via AuthService.becomeLandlord.
  ///
  /// Flow: Google identity -> Firebase credential -> Firebase ID token
  /// -> our backend's /api/auth/google, which verifies that token and
  /// returns our own JWT (same shape as /login and /signup).
  static Future<AuthResult> signInWithGoogle() async {
    try {
      await _ensureGoogleSignInReady();

      final googleUser = await GoogleSignIn.instance.authenticate(
        scopeHint: ['email'],
      );
      final googleIdToken = googleUser.authentication.idToken;
      if (googleIdToken == null) {
        return AuthResult(
          success: false,
          error: 'Google sign-in did not return a token. Please try again.',
        );
      }

      final credential = fb_auth.GoogleAuthProvider.credential(
        idToken: googleIdToken,
      );
      final userCredential =
          await fb_auth.FirebaseAuth.instance.signInWithCredential(credential);
      final firebaseIdToken = await userCredential.user?.getIdToken(true);
      if (firebaseIdToken == null) {
        return AuthResult(
          success: false,
          error: 'Could not complete Google sign-in. Please try again.',
        );
      }

      // Awaited so a failure inside the exchange is handled by this
      // method's catch blocks rather than escaping through the returned Future.
      return await _exchangeGoogleToken(firebaseIdToken);
    } on GoogleSignInException catch (e) {
      debugPrint(
          'Google sign-in GoogleSignInException: code=${e.code}, details=$e');
      if (e.code == GoogleSignInExceptionCode.canceled) {
        // User closed the account picker -- not an error, nothing to show.
        return AuthResult(success: false);
      }
      return AuthResult(
        success: false,
        error: 'Google sign-in failed. Please try again.',
      );
    } catch (e, st) {
      debugPrint('Google sign-in unexpected error: $e\n$st');
      return AuthResult(
        success: false,
        error: 'Google sign-in failed. Please try again.',
      );
    }
  }

  /// Whether an auth response marks a brand-new account.
  ///
  /// The backend returns this flag from `AuthResponse.isNewUser()`, which
  /// Jackson serializes as `newUser` (JavaBeans naming strips the `is`), not
  /// `isNewUser`. Accept both so the client works against the server as it is
  /// today and after the server pins the documented key.
  @visibleForTesting
  static bool isNewUserFlag(dynamic data) {
    if (data is! Map) return false;
    return data['isNewUser'] == true || data['newUser'] == true;
  }

  static Future<AuthResult> _exchangeGoogleToken(
    String firebaseIdToken,
  ) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/google'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'idToken': firebaseIdToken,
            }),
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        await _saveToken(data['token']);
        return AuthResult(success: true, isNewUser: isNewUserFlag(data));
      }

      ApiErrorReporting.reportServerError(
        'POST',
        '/api/auth/google',
        response.statusCode,
        StackTrace.current,
      );

      String errorMsg = 'Google sign-in failed (${response.statusCode})';
      try {
        final body = jsonDecode(response.body);
        if (body['error'] != null) {
          errorMsg = body['error'];
        } else if (body['message'] != null) {
          errorMsg = body['message'];
        }
      } catch (e) {
        debugPrint('Google sign-in: could not parse error body: $e');
      }
      return AuthResult(success: false, error: errorMsg);
    } on SocketException catch (e, stack) {
      ApiErrorReporting.reportCaught(
        'POST',
        '/api/auth/google',
        e,
        stack,
      );
      return AuthResult(
        success: false,
        error: 'Cannot reach server. Check your internet connection.',
      );
    } on http.ClientException catch (e, stack) {
      ApiErrorReporting.reportCaught(
        'POST',
        '/api/auth/google',
        e,
        stack,
      );
      return AuthResult(
        success: false,
        error: 'Connection error. The server may be down.',
      );
    } catch (e, stack) {
      ApiErrorReporting.reportCaught(
        'POST',
        '/api/auth/google',
        e,
        stack,
      );
      return AuthResult(success: false, error: 'Unexpected error: $e');
    }
  }

  /// Sign in with Apple is only offered on iOS for now. Android and web
  /// would need Apple's web-redirect flow, which isn't set up.
  static bool get isAppleSignInAvailable =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  /// Signs in (or signs up) with Apple. Same contract as
  /// [signInWithGoogle]: new and existing accounts both land here, and a
  /// brand-new account starts as a plain TENANT.
  ///
  /// Flow: Apple identity -> Firebase Apple provider -> Firebase ID token
  /// -> our backend's /api/auth/apple, which verifies that token and
  /// returns our own JWT (same shape as /login, /signup and /google).
  static Future<AuthResult> signInWithApple() async {
    if (!isAppleSignInAvailable) {
      return AuthResult(
        success: false,
        error: 'Sign in with Apple is not available on this device.',
      );
    }
    try {
      final provider = fb_auth.AppleAuthProvider()
        ..addScope('email')
        ..addScope('name');
      final userCredential =
          await fb_auth.FirebaseAuth.instance.signInWithProvider(provider);
      final firebaseIdToken = await userCredential.user?.getIdToken();
      if (firebaseIdToken == null) {
        return AuthResult(
          success: false,
          error: 'Could not complete Apple sign-in. Please try again.',
        );
      }

      // Apple shares the user's name only on the very first authorization,
      // so forward whatever Firebase captured for the backend to use if
      // the verified token carries none.
      final name = userCredential.user?.displayName;
      return await _exchangeAppleToken(firebaseIdToken, name);
    } on fb_auth.FirebaseAuthException catch (e) {
      if (e.code == 'canceled' || e.code == 'web-context-canceled') {
        // User dismissed the Apple sheet -- not an error, nothing to show.
        return AuthResult(success: false);
      }
      return AuthResult(
        success: false,
        error: 'Apple sign-in failed. Please try again.',
      );
    } catch (e) {
      return AuthResult(
        success: false,
        error: 'Apple sign-in failed. Please try again.',
      );
    }
  }

  static Future<AuthResult> _exchangeAppleToken(
    String firebaseIdToken,
    String? name,
  ) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/apple'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'idToken': firebaseIdToken,
              if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
            }),
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        await _saveToken(data['token']);
        return AuthResult(success: true, isNewUser: isNewUserFlag(data));
      }

      ApiErrorReporting.reportServerError(
        'POST',
        '/api/auth/apple',
        response.statusCode,
        StackTrace.current,
      );

      String errorMsg = 'Apple sign-in failed (${response.statusCode})';
      try {
        final body = jsonDecode(response.body);
        if (body['error'] != null) {
          errorMsg = body['error'];
        } else if (body['message'] != null) {
          errorMsg = body['message'];
        }
      } catch (e) {
        debugPrint('Apple sign-in: could not parse error body: $e');
      }
      return AuthResult(success: false, error: errorMsg);
    } on SocketException catch (e, stack) {
      ApiErrorReporting.reportCaught(
        'POST',
        '/api/auth/apple',
        e,
        stack,
      );
      return AuthResult(
        success: false,
        error: 'Cannot reach server. Check your internet connection.',
      );
    } on http.ClientException catch (e, stack) {
      ApiErrorReporting.reportCaught(
        'POST',
        '/api/auth/apple',
        e,
        stack,
      );
      return AuthResult(
        success: false,
        error: 'Connection error. The server may be down.',
      );
    } catch (e, stack) {
      ApiErrorReporting.reportCaught(
        'POST',
        '/api/auth/apple',
        e,
        stack,
      );
      return AuthResult(success: false, error: 'Unexpected error: $e');
    }
  }

  /// Changes the current user's password via POST /api/auth/change-password.
  ///
  /// This used to probe three different endpoint paths with four payload
  /// key variants, plus fall back to PUT /api/users/me if all three
  /// 404'd -- leftover from before the backend's shape was settled. That
  /// fallback was also a real bug: PUT /api/users/me only reads name/phone
  /// from its payload and silently ignores an unrecognized `password` key,
  /// so it would return 200 (a harmless no-op profile save) and this
  /// method would report success even though the password was never
  /// actually changed. Now that /api/auth/change-password is a known,
  /// stable endpoint, there's exactly one call and no ambiguity.
  static Future<AuthResult> changePassword(
    String currentPassword,
    String newPassword,
  ) async {
    try {
      final token = await getToken();
      if (token == null) {
        return AuthResult(
          success: false,
          error: 'Not authenticated. Please log in again.',
        );
      }

      final res = await http
          .post(
            Uri.parse('${AppConfig.baseUrl}/api/auth/change-password'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'currentPassword': currentPassword,
              'newPassword': newPassword,
            }),
          )
          .timeout(const Duration(seconds: 8));

      if (res.statusCode == 200 || res.statusCode == 204) {
        return AuthResult(success: true);
      }

      ApiErrorReporting.reportServerError(
        'POST',
        '/api/auth/change-password',
        res.statusCode,
        StackTrace.current,
      );

      String errorMsg = 'Failed to change password (${res.statusCode})';
      try {
        final body = jsonDecode(res.body);
        if (body['error'] != null) errorMsg = body['error'];
      } catch (e) {
        debugPrint('Change password: could not parse error body: $e');
      }
      return AuthResult(success: false, error: errorMsg);
    } on SocketException catch (e, stack) {
      ApiErrorReporting.reportCaught(
        'POST',
        '/api/auth/change-password',
        e,
        stack,
      );
      return AuthResult(success: false, error: 'No internet connection');
    } catch (e, stack) {
      ApiErrorReporting.reportCaught(
        'POST',
        '/api/auth/change-password',
        e,
        stack,
      );
      return AuthResult(success: false, error: 'An unexpected error occurred');
    }
  }

  /// Test seam for persisting the token after a successful auth call, same
  /// rationale as [getTokenOverride]: the real path touches secure storage
  /// and the push-notification platform channel, neither of which exists in
  /// the unit-test environment. Reset to `null` in `tearDown`.
  @visibleForTesting
  static Future<void> Function(String token)? saveTokenOverride;

  static Future<void> _saveToken(String token) async {
    final override = saveTokenOverride;
    if (override != null) {
      await override(token);
    } else {
      await _saveTokenToStorage(token);
    }
    _identifyForCrashReports(token);
  }

  /// The account id in [token]'s `uid` claim, as text, or null if there is
  /// none. Tokens issued before the backend added the claim have no `uid`, so
  /// null is normal and means "unknown account", never an error. Anything that
  /// is not a whole number is ignored, so an email can never end up here.
  @visibleForTesting
  static String? crashUserIdFromToken(String? token) {
    if (token == null || token.isEmpty) return null;
    try {
      final uid = JwtDecoder.decode(token)['uid'];
      if (uid is int) return uid.toString();
      if (uid is String && RegExp(r'^\d+$').hasMatch(uid)) return uid;
    } catch (_) {
      // An unreadable token has no account to name.
    }
    return null;
  }

  static void _identifyForCrashReports(String? token) {
    CrashReporting.setUserId(crashUserIdFromToken(token));
  }

  static Future<void> _saveTokenToStorage(String token) async {
    await _storage.write(key: _tokenKey, value: token);
    await PushNotificationService.reloadForUser();
  }

  /// Test seam for [getToken]. Unlike `shared_preferences`'s
  /// `setMockInitialValues`, `flutter_secure_storage` ships no built-in
  /// test mode -- its real platform channel throws
  /// `MissingPluginException` in the widget-test environment. Set this to
  /// skip storage entirely and return a fixed token; reset to `null` in
  /// `tearDown` so one test's override can't leak into the next.
  @visibleForTesting
  static Future<String?> Function()? getTokenOverride;

  static Future<String?> getToken() {
    final override = getTokenOverride;
    if (override != null) return override();
    return _getTokenFromStorage();
  }

  static Future<String?> _getTokenFromStorage() async {
    String? token;
    try {
      token = await _storage.read(key: _tokenKey);
    } catch (e) {
      // Android's EncryptedSharedPreferences can corrupt its Base64 blob
      // after a backup/restore or KeyStore rotation, causing
      // android.util.Base64.decode to throw ("incorrect ending byte").
      // Wipe the corrupt entry so the next login can write a fresh one.
      debugPrint('Secure storage read failed (corrupt entry?): $e');
      try {
        await _storage.delete(key: _tokenKey);
      } catch (deleteError) {
        debugPrint('Could not clear the corrupt token entry: $deleteError');
      }
      return null;
    }
    if (token == null || token.isEmpty) {
      // Check SharedPreferences for legacy token and migrate to FlutterSecureStorage
      try {
        final prefs = await SharedPreferences.getInstance();
        token = prefs.getString(_tokenKey);
        if (token != null && token.isNotEmpty) {
          await _storage.write(key: _tokenKey, value: token);
          await prefs.remove(_tokenKey);
        }
      } catch (e) {
        debugPrint('Legacy token migration failed: $e');
      }
    }
    return token;
  }

  /// Test seam for [refreshToken], same rationale as [getTokenOverride].
  @visibleForTesting
  static Future<bool> Function()? refreshTokenOverride;

  static Future<bool> refreshToken() {
    final override = refreshTokenOverride;
    if (override != null) return override();
    return _refreshTokenFromServer();
  }

  static Future<bool> _refreshTokenFromServer() async {
    try {
      final token = await getToken();
      if (token == null) return false;
      final response = await http.post(
        Uri.parse('$baseUrl/refresh'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['token'] != null) {
          await _saveToken(data['token']);
          return true;
        }
      }
      ApiErrorReporting.reportServerError(
        'POST',
        '/api/auth/refresh',
        response.statusCode,
        StackTrace.current,
      );
    } catch (e, stack) {
      debugPrint('Token refresh failed: $e');
      ApiErrorReporting.reportCaught(
        'POST',
        '/api/auth/refresh',
        e,
        stack,
      );
    }
    return false;
  }

  static Future<String?> getUserEmail() async {
    final token = await getToken();
    if (token != null) {
      try {
        final Map<String, dynamic> decodedToken = JwtDecoder.decode(token);
        return decodedToken['sub'];
      } catch (e) {
        return null;
      }
    }
    return null;
  }

  static Future<String?> getUserName() async {
    final token = await getToken();
    if (token != null) {
      try {
        final Map<String, dynamic> decodedToken = JwtDecoder.decode(token);
        return decodedToken['name'] ??
            decodedToken['userName'] ??
            (decodedToken['sub'] is String
                ? (decodedToken['sub'] as String).split('@').first
                : null);
      } catch (e) {
        return null;
      }
    }
    return null;
  }

  /// Signs the account out on this device. Calls made while one is already
  /// running share it, as when several requests are refused at once.
  static Future<void> logout() =>
      _logoutInFlight ??= _logout().whenComplete(() => _logoutInFlight = null);

  static Future<void>? _logoutInFlight;

  static Future<void> _logout() async {
    // First, so crash reports stop naming this account even if storage fails.
    CrashReporting.setUserId(null);
    ChatOutbox.clear();
    // Needs the token, so it has to come before the delete below.
    await PushNotificationService.unregisterTokenFromBackend(
      signOutOnRefusal: false,
    );
    await _storage.delete(key: _tokenKey);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_tokenKey);
    } catch (e) {
      debugPrint('Logout: failed to clear legacy SharedPreferences token: $e');
    }
    await PushNotificationService.reloadForUser();

    // Best-effort: only matters for users who signed in with Google, and
    // failure here shouldn't block logout from completing.
    try {
      await fb_auth.FirebaseAuth.instance.signOut();
      await GoogleSignIn.instance.signOut();
      _googleSignInReady = false;
    } catch (e) {
      debugPrint('Logout: Firebase/Google sign-out failed: $e');
    }
  }

  /// A token lasts 30 days, and the server only renews one that is still
  /// valid (`/refresh` needs a signed-in caller). Renewing once a token is more
  /// than a day old keeps anyone who opens the app at least once a month
  /// signed in, instead of sending them to the login screen on day 30.
  static const Duration _renewWhenLessThan = Duration(days: 29);

  static bool _renewing = false;

  /// Whether [token] is due for renewal. A token that cannot be read is not.
  @visibleForTesting
  static bool shouldRenew(String token, {DateTime? now}) {
    try {
      final expires = JwtDecoder.getExpirationDate(token);
      return expires.difference(now ?? DateTime.now()) < _renewWhenLessThan;
    } catch (_) {
      return false;
    }
  }

  /// Renews a token that is still valid, without making anyone wait. If it
  /// fails, nothing changes: the current token stays valid until it expires.
  static void _renewInBackground(String token) {
    if (_renewing || !shouldRenew(token)) return;
    _renewing = true;
    unawaited(() async {
      try {
        await refreshToken();
      } catch (_) {
        // A failed renewal changes nothing: the current token stays valid.
      } finally {
        _renewing = false;
      }
    }());
  }

  static Future<bool> isLoggedIn() async {
    final token = await getToken();
    if (token == null || token.isEmpty) return false;
    try {
      if (JwtDecoder.isExpired(token)) {
        // The server renews only a token that is still valid, so an expired
        // one normally cannot be renewed and the session ends here.
        final refreshed = await refreshToken();
        if (refreshed) return true;
        await logout();
        return false;
      }
      _identifyForCrashReports(token);
      _renewInBackground(token);
      return true;
    } catch (_) {
      await logout();
      return false;
    }
  }
}
