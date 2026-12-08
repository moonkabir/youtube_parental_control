import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Pure Dart PBKDF2-HMAC-SHA256 implementation for secure PIN hashing
/// and constant-time verification without platform-specific crypto dependencies.
class Pbkdf2Hasher {
  static const int defaultIterations = 60000;
  static const int keyLengthBytes = 32;
  static const int saltLengthBytes = 16;

  static Uint8List generateSalt() {
    final rng = Random.secure();
    return Uint8List.fromList(
      List<int>.generate(saltLengthBytes, (_) => rng.nextInt(256)),
    );
  }

  static Uint8List hashPin(
    String pin,
    Uint8List salt, {
    int iterations = defaultIterations,
  }) {
    final passwordBytes = utf8.encode(pin);
    final hmac = Hmac(sha256, passwordBytes);

    // Single 32-byte block (block index = 1)
    final block1Input = Uint8List(salt.length + 4)
      ..setRange(0, salt.length, salt)
      ..[salt.length] = 0
      ..[salt.length + 1] = 0
      ..[salt.length + 2] = 0
      ..[salt.length + 3] = 1;

    var u = Uint8List.fromList(hmac.convert(block1Input).bytes);
    final result = Uint8List.fromList(u);

    for (var i = 1; i < iterations; i++) {
      u = Uint8List.fromList(hmac.convert(u).bytes);
      for (var j = 0; j < result.length; j++) {
        result[j] ^= u[j];
      }
    }
    return result;
  }

  static bool verifyPin(
    String pin,
    Uint8List salt,
    Uint8List expectedHash, {
    int iterations = defaultIterations,
  }) {
    final candidate = hashPin(pin, salt, iterations: iterations);
    if (candidate.length != expectedHash.length) return false;
    var diff = 0;
    for (var i = 0; i < candidate.length; i++) {
      diff |= candidate[i] ^ expectedHash[i];
    }
    return diff == 0;
  }
}

sealed class PinVerificationResult {
  const PinVerificationResult();
}

class PinVerified extends PinVerificationResult {
  const PinVerified();
}

class PinIncorrect extends PinVerificationResult {
  final int remainingAttempts;
  const PinIncorrect(this.remainingAttempts);
}

class PinLockedOut extends PinVerificationResult {
  final int remainingSeconds;
  const PinLockedOut(this.remainingSeconds);
}

class PinNotConfigured extends PinVerificationResult {
  const PinNotConfigured();
}

class PinSecurityService {
  static const _keyHash = 'yt_parental_pin_hash';
  static const _keySalt = 'yt_parental_pin_salt';
  static const _keyAttempts = 'yt_parental_pin_attempts';
  static const _keyLockoutUntil = 'yt_parental_pin_lockout_until';

  static const int maxAttempts = 5;
  static const int lockoutDurationMs = 30000;

  final FlutterSecureStorage _storage;

  PinSecurityService({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  static bool isValidPinFormat(String pin) {
    return pin.length >= 4 &&
        pin.length <= 6 &&
        RegExp(r'^\d+$').hasMatch(pin);
  }

  Future<bool> hasPinConfigured() async {
    final hash = await _storage.read(key: _keyHash);
    final salt = await _storage.read(key: _keySalt);
    return hash != null && salt != null;
  }

  Future<void> setPin(String pin) async {
    if (!isValidPinFormat(pin)) {
      throw ArgumentError('PIN must be 4 to 6 digits.');
    }
    final salt = Pbkdf2Hasher.generateSalt();
    final hash = Pbkdf2Hasher.hashPin(pin, salt);
    await _storage.write(key: _keySalt, value: base64Encode(salt));
    await _storage.write(key: _keyHash, value: base64Encode(hash));
    await _storage.write(key: _keyAttempts, value: '0');
    await _storage.write(key: _keyLockoutUntil, value: '0');
  }

  Future<PinVerificationResult> verifyPin(String pin) async {
    final hashB64 = await _storage.read(key: _keyHash);
    final saltB64 = await _storage.read(key: _keySalt);
    if (hashB64 == null || saltB64 == null) {
      return const PinNotConfigured();
    }

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final lockoutUntil =
        int.tryParse(await _storage.read(key: _keyLockoutUntil) ?? '0') ?? 0;
    if (lockoutUntil > nowMs) {
      final remainingSec = ((lockoutUntil - nowMs) / 1000).ceil().clamp(1, 60);
      return PinLockedOut(remainingSec);
    }

    final salt = base64Decode(saltB64);
    final expectedHash = base64Decode(hashB64);
    final matches = Pbkdf2Hasher.verifyPin(pin, salt, expectedHash);

    if (matches) {
      await _storage.write(key: _keyAttempts, value: '0');
      await _storage.write(key: _keyLockoutUntil, value: '0');
      return const PinVerified();
    }

    final attempts =
        (int.tryParse(await _storage.read(key: _keyAttempts) ?? '0') ?? 0) + 1;
    if (attempts >= maxAttempts) {
      await _storage.write(key: _keyAttempts, value: '0');
      await _storage.write(
        key: _keyLockoutUntil,
        value: (nowMs + lockoutDurationMs).toString(),
      );
      return const PinLockedOut(lockoutDurationMs ~/ 1000);
    }

    await _storage.write(key: _keyAttempts, value: attempts.toString());
    return PinIncorrect(maxAttempts - attempts);
  }

  Future<PinVerificationResult> clearPin(String currentPin) async {
    final result = await verifyPin(currentPin);
    if (result is! PinVerified) return result;

    await _storage.delete(key: _keyHash);
    await _storage.delete(key: _keySalt);
    await _storage.write(key: _keyAttempts, value: '0');
    await _storage.write(key: _keyLockoutUntil, value: '0');
    return const PinVerified();
  }
}
