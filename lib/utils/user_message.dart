import 'package:flutter/foundation.dart';
import 'package:roost_app/services/api_service.dart';

/// What to show a person when a request fails.
///
/// An [ApiException] message is written for people, so it is shown as is
/// (falling back to [fallback] when it is blank). Anything else (a parse
/// error from a malformed response, a failed cast) is a contract or code
/// problem the person cannot act on: [fallback] is returned and the detail
/// is logged, tagged with [source] so the log line can be traced.
String userMessage(Object error, String fallback, {required String source}) {
  if (error is ApiException) return error.toUserMessage(fallback);
  debugPrint('$source: $error');
  return fallback;
}
