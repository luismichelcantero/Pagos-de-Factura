import 'package:flutter/foundation.dart';
import 'package:pago_de_facturas/models/app_settings.dart';
import 'package:pago_de_facturas/services/local_storage_service.dart';
import 'package:pago_de_facturas/services/settings_service.dart';
import 'package:pago_de_facturas/services/biometric_service.dart';

class PinLockState extends ChangeNotifier {
  final SettingsService _settingsService;
  final BiometricService _biometricService = BiometricService();
  bool _initialized = false;
  bool _enabled = false;
  bool _biometricEnabled = false;
  bool _biometricAvailable = false;
  bool _unlocked = false;

  PinLockState(LocalStorageService storage) : _settingsService = SettingsService(storage);

  bool get initialized => _initialized;
  bool get enabled => _enabled;
  bool get biometricEnabled => _biometricEnabled;
  bool get biometricAvailable => _biometricAvailable;
  bool get unlocked => _unlocked;

  Future<void> init() async {
    try {
      final s = await _settingsService.load();
      _enabled = s.pinEnabled;
      _biometricEnabled = s.biometricEnabled;
      _biometricAvailable = await _biometricService.isBiometricAvailable();
      // On app start, consider locked if feature enabled
      _unlocked = !_enabled;
    } catch (e) {
      _enabled = false;
      _biometricEnabled = false;
      _biometricAvailable = false;
      _unlocked = true;
    } finally {
      _initialized = true;
      notifyListeners();
    }
  }

  Future<bool> unlock(String pin) async {
    final ok = await _settingsService.verifyPin(pin);
    if (ok) {
      _unlocked = true;
      notifyListeners();
    }
    return ok;
  }

  Future<bool> unlockWithBiometric() async {
    if (!_biometricEnabled || !_biometricAvailable) return false;
    final ok = await _biometricService.authenticate(
      reason: 'Autenticar para desbloquear la app',
    );
    if (ok) {
      _unlocked = true;
      notifyListeners();
    }
    return ok;
  }

  void lock() {
    if (_enabled) {
      _unlocked = false;
      notifyListeners();
    }
  }

  Future<void> onSettingsChanged(AppSettings s) async {
    _enabled = s.pinEnabled;
    _biometricEnabled = s.biometricEnabled;
    _biometricAvailable = await _biometricService.isBiometricAvailable();
    if (_enabled == false) {
      _unlocked = true;
    }
    notifyListeners();
  }
}
