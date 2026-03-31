import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

/// Service to manage biometric authentication (fingerprint, Face ID, etc.)
class BiometricService {
  final LocalAuthentication _auth = LocalAuthentication();

  /// Check if the platform supports biometric authentication
  bool get _isPlatformSupported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// Check if the device supports biometric authentication
  Future<bool> isDeviceSupported() async {
    if (!_isPlatformSupported) return false;
    try {
      return await _auth.isDeviceSupported();
    } catch (e) {
      return false;
    }
  }

  /// Check if biometric authentication is available (device supports it and user has enrolled)
  Future<bool> isBiometricAvailable() async {
    if (!_isPlatformSupported) return false;
    try {
      final isSupported = await _auth.isDeviceSupported();
      if (!isSupported) return false;

      final canCheck = await _auth.canCheckBiometrics;
      if (!canCheck) return false;

      final availableBiometrics = await _auth.getAvailableBiometrics();
      return availableBiometrics.isNotEmpty;
    } catch (e) {
      return false;
    }
  }

  /// Get the type of biometric available on the device
  Future<String> getBiometricType() async {
    if (!_isPlatformSupported) return 'Biometría';
    try {
      final availableBiometrics = await _auth.getAvailableBiometrics();
      if (availableBiometrics.contains(BiometricType.face)) {
        return 'Face ID';
      } else if (availableBiometrics.contains(BiometricType.fingerprint)) {
        return 'Huella digital';
      } else if (availableBiometrics.contains(BiometricType.iris)) {
        return 'Iris';
      } else if (availableBiometrics.isNotEmpty) {
        return 'Biometría';
      }
      return 'Biometría';
    } catch (e) {
      return 'Biometría';
    }
  }

  /// Authenticate the user using biometric authentication
  /// Returns true if authentication was successful, false otherwise
  Future<bool> authenticate({
    String reason = 'Autenticar para acceder a la app',
  }) async {
    if (!_isPlatformSupported) {
      return false;
    }
    try {
      final isAvailable = await isBiometricAvailable();
      if (!isAvailable) {
        return false;
      }

      final authenticated = await _auth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false,
        ),
      );

      return authenticated;
    } on PlatformException catch (e) {
      return false;
    } catch (e) {
      return false;
    }
  }

  /// Stop any ongoing authentication
  Future<void> stopAuthentication() async {
    try {
      await _auth.stopAuthentication();
    } catch (e) {
    }
  }
}
