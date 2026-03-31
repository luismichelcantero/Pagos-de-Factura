import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:pago_de_facturas/services/backup_service.dart';
import 'package:pago_de_facturas/services/local_storage_service.dart';

/// Servicio para sincronización automática con la nube
/// 
/// Este servicio se activará cuando el usuario conecte Firebase o Supabase
/// y permitirá sincronizar automáticamente los datos con la nube cada cierto tiempo.
class AutoSyncService {
  final BackupService _backupService;
  final LocalStorageService _storage;
  
  Timer? _syncTimer;
  bool _isEnabled = false;
  Duration _syncInterval = const Duration(hours: 1); // Por defecto cada hora

  AutoSyncService(this._backupService, this._storage);

  /// Inicia la sincronización automática
  Future<void> startAutoSync({Duration? interval}) async {
    if (_isEnabled) {
      return;
    }

    _syncInterval = interval ?? _syncInterval;
    _isEnabled = true;

    // Guardar configuración
    await _storage.setString('auto_sync_enabled', 'true');
    await _storage.setString('auto_sync_interval_hours', _syncInterval.inHours.toString());

    // Iniciar timer
    _syncTimer = Timer.periodic(_syncInterval, (_) => _performAutoSync());
  }

  /// Detiene la sincronización automática
  Future<void> stopAutoSync() async {
    if (!_isEnabled) return;

    _syncTimer?.cancel();
    _syncTimer = null;
    _isEnabled = false;

    await _storage.setString('auto_sync_enabled', 'false');
  }

  /// Realiza una sincronización manual inmediata
  Future<AutoSyncResult> syncNow() async {
    return await _performAutoSync();
  }

  /// Obtiene el estado actual de la sincronización automática
  bool get isEnabled => _isEnabled;

  /// Obtiene el intervalo de sincronización
  Duration get syncInterval => _syncInterval;

  /// Carga la configuración guardada
  Future<void> loadConfig() async {
    try {
      final enabled = _storage.getString('auto_sync_enabled') == 'true';
      final hoursStr = _storage.getString('auto_sync_interval_hours');
      final hours = int.tryParse(hoursStr ?? '1') ?? 1;
      
      _syncInterval = Duration(hours: hours);
      
      if (enabled) {
        await startAutoSync();
      }
    } catch (e) {
    }
  }

  /// Realiza la sincronización con la nube
  Future<AutoSyncResult> _performAutoSync() async {
    try {
      // TODO: Implementar sincronización real cuando se conecte backend
      // Por ahora, solo registramos el intento
      final result = await _backupService.syncToCloud();
      
      final now = DateTime.now();
      await _storage.setString('last_auto_sync', now.toIso8601String());
      
      if (result.success) {
        await _storage.setString('last_successful_sync', now.toIso8601String());
        return AutoSyncResult(
          success: true,
          message: 'Sincronización completada',
          timestamp: now,
        );
      } else {
        return AutoSyncResult(
          success: false,
          message: result.message,
          timestamp: now,
        );
      }
    } catch (e) {
      return AutoSyncResult(
        success: false,
        message: 'Error en la sincronización: $e',
        timestamp: DateTime.now(),
      );
    }
  }

  /// Obtiene información del último intento de sincronización
  Future<LastSyncInfo?> getLastSyncInfo() async {
    try {
      final lastAttempt = _storage.getString('last_auto_sync');
      final lastSuccess = _storage.getString('last_successful_sync');
      
      if (lastAttempt == null) return null;
      
      return LastSyncInfo(
        lastAttempt: DateTime.parse(lastAttempt),
        lastSuccess: lastSuccess != null ? DateTime.parse(lastSuccess) : null,
      );
    } catch (e) {
      return null;
    }
  }

  /// Limpia los recursos
  void dispose() {
    _syncTimer?.cancel();
  }
}

/// Resultado de sincronización automática
class AutoSyncResult {
  final bool success;
  final String message;
  final DateTime timestamp;

  AutoSyncResult({
    required this.success,
    required this.message,
    required this.timestamp,
  });
}

/// Información del último intento de sincronización
class LastSyncInfo {
  final DateTime lastAttempt;
  final DateTime? lastSuccess;

  LastSyncInfo({
    required this.lastAttempt,
    this.lastSuccess,
  });

  bool get wasSuccessful => lastSuccess != null;
}
