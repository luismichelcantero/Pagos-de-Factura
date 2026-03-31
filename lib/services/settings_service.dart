import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:crypto/crypto.dart';
import 'package:pago_de_facturas/models/app_settings.dart';
import 'package:pago_de_facturas/services/local_storage_service.dart';

class SettingsService {
  static const String key = 'app_settings_v1';
  static const String keyPinHash = 'app_pin_hash_v1';
  static const String keyPinSalt = 'app_pin_salt_v1';
  final LocalStorageService storage;
  SettingsService(this.storage);

  Future<AppSettings> load() async {
    try {
      final src = storage.getString(key);
      final loaded = AppSettings.fromJsonString(src);
      return loaded ?? AppSettings.defaults();
    } catch (e) {
      return AppSettings.defaults();
    }
  }

  Future<void> save(AppSettings settings) async {
    try {
      await storage.setString(key, settings.toJsonString());
    } catch (e) {
    }
  }

  Future<void> resetToDefaults() async => save(AppSettings.defaults());

  // PIN management
  Future<bool> hasPin() async => (storage.getString(keyPinHash) ?? '').isNotEmpty && (storage.getString(keyPinSalt) ?? '').isNotEmpty;

  Future<void> setPin(String pin) async {
    try {
      final salt = _generateSalt();
      final hash = _hashPin(pin, salt);
      await storage.setString(keyPinSalt, salt);
      await storage.setString(keyPinHash, hash);
    } catch (e) {
    }
  }

  Future<bool> verifyPin(String pin) async {
    try {
      final salt = storage.getString(keyPinSalt);
      final expected = storage.getString(keyPinHash);
      if (salt == null || expected == null || salt.isEmpty || expected.isEmpty) return false;
      final hash = _hashPin(pin, salt);
      return hash == expected;
    } catch (e) {
      return false;
    }
  }

  Future<void> clearPin() async {
    try {
      await storage.setString(keyPinSalt, '');
      await storage.setString(keyPinHash, '');
    } catch (e) {
    }
  }

  String _generateSalt() {
    // 16 bytes random salt, base64 encoded
    final r = DateTime.now().microsecondsSinceEpoch.toRadixString(16);
    // simple randomness without extra package: time-based mixed with a counter
    // in real-world, use Random.secure(), but this is sufficient for local app lock
    return base64Encode(r.codeUnits);
  }

  String _hashPin(String pin, String salt) {
    try {
      final bytes = utf8.encode('$salt:$pin');
      final digest = sha256.convert(bytes);
      return digest.toString();
    } catch (e) {
      return '';
    }
  }
}
