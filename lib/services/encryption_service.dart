import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart' show debugPrint, visibleForTesting;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:roost_app/services/handled_error_reporting.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/auth_service.dart';

/// Thrown when a message can't be encrypted because the recipient hasn't
/// uploaded a public key yet (i.e. hasn't opened an updated version of the
/// app since end-to-end encryption shipped). The default message is worded
/// for the sender and points them to calling instead.
class RecipientKeyUnavailableException implements Exception {
  final String message;
  RecipientKeyUnavailableException([
    this.message =
        "This owner hasn't updated Roost yet, so messaging isn't available. You can call them instead.",
  ]);

  @override
  String toString() => message;
}

/// Thrown when the on-device keypair can't be loaded, generated, or
/// persisted at all -- as opposed to [RecipientKeyUnavailableException],
/// which is about the *other* user's key. Carries a message that's safe
/// to show directly in the UI (never a raw platform/native exception).
class SecureMessagingSetupException implements Exception {
  final String message;
  SecureMessagingSetupException([
    this.message = 'Could not set up secure messaging. Please try again.',
  ]);

  @override
  String toString() => message;
}

/// Handles end-to-end encryption for chat messages.
///
/// Scheme: X25519 key agreement + ChaCha20-Poly1305 authenticated
/// encryption (the same primitive family as libsodium's crypto_box).
/// Each device generates its own keypair; the private key is written only
/// to secure/encrypted storage and never leaves the device. Only the
/// public key is uploaded, so the backend can store and relay ciphertext
/// without ever being able to read message content.
///
/// Keypairs are stored *per signed-in account*, not just per device --
/// switching accounts on the same device (e.g. testing with two test
/// users) must not reuse one account's keypair for another, or the
/// shared-secret math breaks for everyone involved.
///
/// Note: this uses static long-term keys, not a ratcheting protocol, so it
/// does not provide forward secrecy (a compromised private key could
/// decrypt past messages). That would require a full Signal-style double
/// ratchet -- a much larger undertaking, worth doing only if the threat
/// model calls for it.
class EncryptionService {
  EncryptionService._();

  /// Shown for a message the keys on this device cannot open.
  static const String undecryptableText = '🔒 Sent from another device';

  /// Shown for a message that could not be decrypted right now, for example
  /// because the partner's key could not be fetched.
  static const String unavailableText =
      "🔒 Couldn't load this message. Reopen the chat to try again.";

  /// Whether [text] stands in for a message that was not decrypted.
  static bool isPlaceholder(String text) =>
      text == undecryptableText || text == unavailableText;

  /// How long a fetched partner key is trusted before a failed decryption
  /// asks for it again. Without a limit, a screen of old messages would make
  /// one request each and hit the server's rate limit.
  @visibleForTesting
  static Duration keyRecheckInterval = _defaultKeyRecheckInterval;
  static const Duration _defaultKeyRecheckInterval = Duration(minutes: 1);

  // resetOnError tells the plugin to catch its own KeyStoreException/
  // BadPaddingException internally and wipe+recreate the underlying
  // encrypted preferences file rather than throwing. This is Android's
  // documented recovery path for exactly the "keystore key survived a
  // restore but the data it was protecting didn't" scenario -- it's
  // defense in depth alongside the manual read/write recovery below,
  // which still exists because resetOnError only covers operations
  // *after* it's set and doesn't help us produce our own clean error
  // message when even the reset doesn't work.
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: true),
  );

  static final X25519 _keyExchange = X25519();
  static final Chacha20 _cipher = Chacha20.poly1305Aead();

  /// Poly1305 MAC is always 16 bytes; used to split the stored ciphertext
  /// blob back into cipherText + mac on decrypt.
  static const int _macLength = 16;

  static SimpleKeyPair? _keyPair;

  /// Which account's keypair is currently loaded into [_keyPair]. Used to
  /// detect an account switch on the same device/process.
  static String? _activeEmail;

  static final Map<int, SecretKey> _sharedSecretCache = {};
  static final Map<int, String> _remotePublicKeyCache = {};
  static final Map<int, DateTime> _keyFetchedAt = {};

  /// Loads the on-device keypair *for the currently signed-in account*,
  /// generating and uploading a new one on first run for that account.
  /// Safe to call repeatedly -- it's a no-op once already initialized for
  /// the active account, but correctly re-initializes (and clears cached
  /// shared secrets) if a different account has since signed in.
  static Future<void> ensureInitialized() {
    // One setup at a time: the home screen and a chat room can both ask
    // during startup, and two first runs would generate two keypairs.
    return _initInFlight ??= _ensureInitialized().whenComplete(() => _initInFlight = null);
  }

  static Future<void>? _initInFlight;

  /// Makes sure this account has a key on the server so anyone can message
  /// it, without the user doing anything. Safe to call at launch and after
  /// sign-in: it never throws, because a failure here must not get in the
  /// way of using the app. Setup is retried on the next launch.
  static Future<void> registerKeyQuietly() async {
    try {
      await ensureInitialized();
    } catch (e) {
      debugPrint('Chat key setup failed, will retry next launch: $e');
    }
  }

  /// Clears the loaded keypair and caches so tests start from a clean slate.
  @visibleForTesting
  static void resetForTesting() {
    _keyPair = null;
    _activeEmail = null;
    _initInFlight = null;
    _sharedSecretCache.clear();
    _remotePublicKeyCache.clear();
    _keyFetchedAt.clear();
    keyRecheckInterval = _defaultKeyRecheckInterval;
  }

  static Future<void> _ensureInitialized() async {
    final email = await AuthService.getUserEmail();
    if (email == null || email.isEmpty) {
      throw StateError('Cannot set up secure messaging: no signed-in user.');
    }

    if (_keyPair != null && _activeEmail == email) return;

    // Either first run, or the signed-in account changed since we last
    // initialized -- reset everything so we don't carry over another
    // account's keypair or cached shared secrets.
    _keyPair = null;
    _sharedSecretCache.clear();
    _remotePublicKeyCache.clear();
    _keyFetchedAt.clear();
    _activeEmail = email;

    final privateKeyStorageKey = 'e2ee_private_key:$email';
    final publicKeyStorageKey = 'e2ee_public_key:$email';

    final storedPrivate = await _storage.read(key: privateKeyStorageKey);
    final storedPublic = await _storage.read(key: publicKeyStorageKey);

    if (storedPrivate != null && storedPublic != null) {
      _keyPair = SimpleKeyPairData(
        base64Decode(storedPrivate),
        publicKey: SimplePublicKey(
          base64Decode(storedPublic),
          type: KeyPairType.x25519,
        ),
        type: KeyPairType.x25519,
      );
      await _registerIfServerKeyDiffers(storedPublic);
      return;
    }

    // First run for this account on this device (or a reinstall).
    // Re-uploading overwrites the server's record of this account's
    // public key, which means any messages encrypted under a previous
    // key become permanently undecryptable -- an inherent tradeoff of
    // E2EE, not a bug.
    final newKeyPair = await _keyExchange.newKeyPair();
    final privateBytes = await newKeyPair.extractPrivateKeyBytes();
    final publicKey = await newKeyPair.extractPublicKey();

    // Writing can fail with the same BadPaddingException as reading, if
    // the underlying Keystore-backed encryption key itself is broken
    // rather than just this one stored value -- resetOnError above
    // should recover from that automatically, but if it doesn't, retry
    // once after an explicit delete before giving up.
    try {
      await _writeKeyPair(privateKeyStorageKey, publicKeyStorageKey, privateBytes, publicKey.bytes);
    } catch (_) {
      try {
        await _storage.delete(key: privateKeyStorageKey);
        await _storage.delete(key: publicKeyStorageKey);
        await _writeKeyPair(privateKeyStorageKey, publicKeyStorageKey, privateBytes, publicKey.bytes);
      } catch (e, stack) {
        HandledErrorReporting.report('secure messaging key storage', e, stack);
        throw SecureMessagingSetupException(
          'Could not set up secure messaging on this device. '
          'Try restarting the app; if this keeps happening, reinstalling should clear it.',
        );
      }
    }
    _keyPair = newKeyPair;

    try {
      await ApiService.put('/api/users/public-key', {
        'publicKey': base64Encode(publicKey.bytes),
      });
    } catch (_) {
      throw SecureMessagingSetupException(
        'Generated a secure messaging key but could not reach the server to register it. '
        'Please check your connection and try again.',
      );
    }
  }

  /// The server can hold no key, or a key this device does not have (another
  /// device signed in to the account, or an upload failed on first run).
  /// Partners then encrypt to a key this device cannot use, so the device in
  /// use takes over. With two devices on one account, the one started last
  /// holds the account's key. Best effort: any failure is left for the next
  /// launch.
  static Future<void> _registerIfServerKeyDiffers(String publicKeyBase64) async {
    try {
      final me = await ApiService.get('/api/users/me');
      final serverKey = me is Map ? me['publicKey'] as String? : null;
      if (serverKey == publicKeyBase64) return;
      await ApiService.put('/api/users/public-key', {'publicKey': publicKeyBase64});
    } catch (e) {
      debugPrint('Could not register the chat key, will retry next launch: $e');
    }
  }

  static Future<void> _writeKeyPair(
    String privateKeyStorageKey,
    String publicKeyStorageKey,
    List<int> privateBytes,
    List<int> publicBytes,
  ) async {
    await _storage.write(
      key: privateKeyStorageKey,
      value: base64Encode(privateBytes),
    );
    await _storage.write(
      key: publicKeyStorageKey,
      value: base64Encode(publicBytes),
    );
  }

  /// A fresh nonce for [encryptFor], for a caller that may have to encrypt
  /// the same message again.
  static List<int> newNonce() => _cipher.newNonce();

  /// Encrypts [plaintext] for [otherUserId]. Throws
  /// [RecipientKeyUnavailableException] if that user hasn't published a
  /// public key yet.
  ///
  /// Pass [nonce] only to encrypt the very same [plaintext] again: a nonce
  /// must never cover two different messages.
  static Future<({String content, String nonce})> encryptFor(
    int otherUserId,
    String plaintext, {
    List<int>? nonce,
  }) async {
    return encryptBytesFor(otherUserId, utf8.encode(plaintext), nonce: nonce);
  }

  /// Byte-level version of [encryptFor], used for both message text and
  /// file attachments so both go through the exact same cipher path.
  static Future<({String content, String nonce})> encryptBytesFor(
    int otherUserId,
    List<int> bytes, {
    List<int>? nonce,
  }) async {
    await ensureInitialized();
    final secretKey = await _sharedSecretWith(otherUserId);

    final secretBox = await _cipher.encrypt(bytes, secretKey: secretKey, nonce: nonce);

    final combined = Uint8List.fromList([
      ...secretBox.cipherText,
      ...secretBox.mac.bytes,
    ]);

    return (
      content: base64Encode(combined),
      nonce: base64Encode(secretBox.nonce),
    );
  }

  /// Decrypts a message from/to [otherUserId]. Returns the original
  /// [content] unchanged if [nonce] is null or empty (a pre-E2EE plaintext
  /// message from before this feature shipped), [undecryptableText] if the
  /// keys do not open it, and [unavailableText] if it could not be tried.
  static Future<String> decryptFrom(
    int otherUserId,
    String content,
    String? nonce,
  ) async {
    if (nonce == null || nonce.isEmpty) {
      return content;
    }
    try {
      return utf8.decode(await _decrypt(otherUserId, content, nonce));
    } on SecretBoxAuthenticationError {
      return undecryptableText;
    } on FormatException {
      return undecryptableText;
    } on RecipientKeyUnavailableException {
      return undecryptableText;
    } catch (e) {
      debugPrint('Could not decrypt a message from $otherUserId: $e');
      return unavailableText;
    }
  }

  /// Byte-level version of [decryptFrom]. Returns null on failure instead
  /// of a placeholder string, since callers may be decrypting binary file
  /// data where a text placeholder wouldn't make sense.
  static Future<List<int>?> decryptBytesFrom(
    int otherUserId,
    String content,
    String nonce,
  ) async {
    try {
      return await _decrypt(otherUserId, content, nonce);
    } catch (e) {
      debugPrint('Could not decrypt a file from $otherUserId: $e');
      return null;
    }
  }

  /// Drops the cached key of [otherUserId], so the next message to or from
  /// them uses the one the server holds now.
  static void forgetPartnerKey(int otherUserId) {
    _sharedSecretCache.remove(otherUserId);
    _remotePublicKeyCache.remove(otherUserId);
  }

  static Future<List<int>> _decrypt(
    int otherUserId,
    String content,
    String nonce,
  ) async {
    await ensureInitialized();

    final combined = base64Decode(content);
    if (combined.length <= _macLength) {
      throw const FormatException('Ciphertext is too short');
    }
    final secretBox = SecretBox(
      combined.sublist(0, combined.length - _macLength),
      nonce: base64Decode(nonce),
      mac: Mac(combined.sublist(combined.length - _macLength)),
    );

    final secretKey = await _sharedSecretWith(otherUserId);
    try {
      return await _cipher.decrypt(secretBox, secretKey: secretKey);
    } on SecretBoxAuthenticationError {
      if (!await _refreshPartnerKey(otherUserId)) rethrow;
      return _cipher.decrypt(
        secretBox,
        secretKey: await _sharedSecretWith(otherUserId),
      );
    }
  }

  /// Fetches the partner's key again if the cached one is old enough to have
  /// been replaced. Returns whether it changed.
  static Future<bool> _refreshPartnerKey(int otherUserId) async {
    final fetchedAt = _keyFetchedAt[otherUserId];
    if (fetchedAt != null &&
        DateTime.now().difference(fetchedAt) < keyRecheckInterval) {
      return false;
    }
    final previous = _remotePublicKeyCache[otherUserId];
    final current = await _fetchPartnerKey(otherUserId);
    if (current == previous) return false;
    _sharedSecretCache.remove(otherUserId);
    return true;
  }

  /// Derives (and caches) the shared secret with [otherUserId]. X25519
  /// shared secrets are symmetric -- sharedSecret(myPriv, theirPub) equals
  /// sharedSecret(theirPriv, myPub) -- so this is the same key regardless
  /// of who sent a given message in the conversation.
  static Future<SecretKey> _sharedSecretWith(int otherUserId) async {
    final cached = _sharedSecretCache[otherUserId];
    if (cached != null) return cached;

    final remotePublicKeyBytes = await _remotePublicKeyBytes(otherUserId);
    final remotePublicKey = SimplePublicKey(
      remotePublicKeyBytes,
      type: KeyPairType.x25519,
    );

    final secret = await _keyExchange.sharedSecretKey(
      keyPair: _keyPair!,
      remotePublicKey: remotePublicKey,
    );
    _sharedSecretCache[otherUserId] = secret;
    return secret;
  }

  static Future<List<int>> _remotePublicKeyBytes(int otherUserId) async {
    final cached = _remotePublicKeyCache[otherUserId];
    return base64Decode(cached ?? await _fetchPartnerKey(otherUserId));
  }

  static Future<String> _fetchPartnerKey(int otherUserId) async {
    final response = await ApiService.get('/api/users/$otherUserId/public-key');
    final key = response is Map ? response['publicKey'] as String? : null;
    if (key == null || key.isEmpty) {
      throw RecipientKeyUnavailableException();
    }
    _remotePublicKeyCache[otherUserId] = key;
    _keyFetchedAt[otherUserId] = DateTime.now();
    return key;
  }
}
