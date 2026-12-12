import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Stores the parental gate PIN as a salted PBKDF2-HMAC-SHA256 hash instead of
/// the digits themselves, so a copy of the secure-storage blob does not reveal
/// the PIN.
///
/// Stored format: `pbkdf2-sha256$<iterations>$<salt base64>$<hash base64>`.
/// A PIN saved by an older build is plain digits; it still verifies once and is
/// upgraded to the hashed form on that first successful unlock.
class SecureStorageService {
  static const String _scheme = 'pbkdf2-sha256';
  static const int _iterations = 60000;
  static const int _saltBytes = 16;
  static const int _hashBytes = 32;

  final FlutterSecureStorage _storage;

  SecureStorageService({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(encryptedSharedPreferences: true),
            iOptions: IOSOptions(
              accessibility: KeychainAccessibility.first_unlock,
            ),
          );

  static const String _keyActiveUserId = 'active_user_id';
  static const String _keyParentalPin = 'parental_gate_pin';
  static const String _keyFailedAttempts = 'parental_failed_attempts';
  static const String _keyLockUntil = 'parental_lock_until';

  Future<void> saveActiveUserId(String userId) async {
    await _storage.write(key: _keyActiveUserId, value: userId);
  }

  Future<String?> getActiveUserId() async {
    return await _storage.read(key: _keyActiveUserId);
  }

  Future<void> saveParentalPin(String pin) async {
    if (!RegExp(r'^\d{4,8}$').hasMatch(pin)) {
      throw ArgumentError('PIN must contain 4 to 8 digits');
    }
    await _storage.write(key: _keyParentalPin, value: _hashPin(pin));
  }

  Future<String?> getParentalPin() async {
    return await _storage.read(key: _keyParentalPin);
  }

  Future<bool> verifyParentalPin(String pin) async {
    final now = DateTime.now();
    final lockValue = await _storage.read(key: _keyLockUntil);
    final lockUntil = DateTime.tryParse(lockValue ?? '');
    if (lockUntil != null && lockUntil.isAfter(now)) return false;
    final saved = await getParentalPin();
    if (saved == null) return false;

    var matches = false;
    if (saved.startsWith('$_scheme\$')) {
      matches = _verifyHashed(pin, saved);
    } else if (saved == pin) {
      // PIN written by an older build: accept once, then store the hash.
      matches = true;
      await _storage.write(key: _keyParentalPin, value: _hashPin(pin));
    }

    if (matches) {
      await _storage.delete(key: _keyFailedAttempts);
      await _storage.delete(key: _keyLockUntil);
      return true;
    }
    final attempts = lockUntil != null
        ? 1
        : (int.tryParse(await _storage.read(key: _keyFailedAttempts) ?? '') ??
                  0) +
              1;
    if (attempts >= 5) {
      await _storage.write(
        key: _keyLockUntil,
        value: now.add(const Duration(minutes: 5)).toIso8601String(),
      );
    }
    await _storage.write(key: _keyFailedAttempts, value: '$attempts');
    return false;
  }

  Future<void> clearAll() async {
    await _storage.deleteAll();
  }

  String _hashPin(String pin) {
    final random = Random.secure();
    final salt = Uint8List.fromList(
      List<int>.generate(_saltBytes, (_) => random.nextInt(256)),
    );
    final hash = _pbkdf2(pin, salt, _iterations, _hashBytes);
    return '$_scheme\$$_iterations\$${base64.encode(salt)}\$${base64.encode(hash)}';
  }

  bool _verifyHashed(String pin, String stored) {
    final parts = stored.split('\$');
    if (parts.length != 4) return false;
    final iterations = int.tryParse(parts[1]);
    if (iterations == null || iterations <= 0) return false;
    Uint8List salt;
    Uint8List expected;
    try {
      salt = base64.decode(parts[2]);
      expected = base64.decode(parts[3]);
    } catch (_) {
      return false;
    }
    final actual = _pbkdf2(pin, salt, iterations, expected.length);
    return _constantTimeEquals(actual, expected);
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  /// PBKDF2-HMAC-SHA256, single block per output chunk.
  static Uint8List _pbkdf2(
    String pin,
    Uint8List salt,
    int iterations,
    int keyLength,
  ) {
    final hmac = Hmac(sha256, utf8.encode(pin));
    final output = <int>[];
    var blockIndex = 1;
    while (output.length < keyLength) {
      final block = <int>[
        ...salt,
        (blockIndex >> 24) & 0xff,
        (blockIndex >> 16) & 0xff,
        (blockIndex >> 8) & 0xff,
        blockIndex & 0xff,
      ];
      var u = hmac.convert(block).bytes;
      final t = List<int>.from(u);
      for (var i = 1; i < iterations; i++) {
        u = hmac.convert(u).bytes;
        for (var j = 0; j < t.length; j++) {
          t[j] ^= u[j];
        }
      }
      output.addAll(t);
      blockIndex++;
    }
    return Uint8List.fromList(output.sublist(0, keyLength));
  }
}
