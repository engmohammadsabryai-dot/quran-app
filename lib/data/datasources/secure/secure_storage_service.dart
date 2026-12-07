import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureStorageService {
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
  static const String _keyParentalPin = 'parental_gate_pin_device_verified_v2';
  static const String _legacyParentalPin = 'parental_gate_pin';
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
    await _storage.write(key: _keyParentalPin, value: pin);
    await _storage.delete(key: _legacyParentalPin);
    await _storage.delete(key: _keyFailedAttempts);
    await _storage.delete(key: _keyLockUntil);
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
    if (saved == pin) {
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
}
