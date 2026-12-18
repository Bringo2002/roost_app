import 'dart:math';

final Random _random = Random.secure();

/// A random key for one logical request, as 32 lowercase hex characters.
///
/// Sent with the request that creates something, so that if the answer is
/// lost and the request is repeated, the server can tell it is the same
/// request and not make a second copy. Make one per thing being created and
/// reuse it for every repeat of that request.
String newRequestKey() {
  final buffer = StringBuffer();
  for (var i = 0; i < 16; i++) {
    buffer.write(_random.nextInt(256).toRadixString(16).padLeft(2, '0'));
  }
  return buffer.toString();
}
