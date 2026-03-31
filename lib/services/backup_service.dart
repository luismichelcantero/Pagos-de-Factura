import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pago_de_facturas/services/local_storage_service.dart';
import 'package:pago_de_facturas/services/settings_service.dart';
import 'package:pago_de_facturas/services/advance_payment_service.dart';
import 'package:pago_de_facturas/services/google_drive_service.dart';

/// Servicio completo de backup y sincronización de datos
class BackupService {
  final LocalStorageService _storage;
  final SettingsService _settings;
  final AdvancePaymentService _advancePaymentService;
  final GoogleDriveService _driveService;

  BackupService(
    this._storage, 
    this._settings, 
    this._advancePaymentService,
    this._driveService,
  );

  /// Exporta todos los datos de la app a un archivo JSON local
  Future<String?> exportBackupToFile() async {
    try {
      final backupData = await _createBackupData();
      final jsonString = jsonEncode(backupData);

      // Generar nombre de archivo con timestamp
      final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-').split('.')[0];
      final fileName = 'backup_pago_facturas_$timestamp.json';

      if (kIsWeb) {
        return null;
      } else {
        // En móvil, guardar en directorio de documentos
        final directory = await getApplicationDocumentsDirectory();
        final filePath = '${directory.path}/$fileName';
        final file = File(filePath);
        await file.writeAsString(jsonString);
        await _saveLastBackupInfo();
        return filePath;
      }
    } catch (e) {
      return null;
    }
  }

  /// Comparte el archivo de backup usando share_plus
  Future<bool> shareBackup() async {
    try {
      final backupData = await _createBackupData();
      final jsonString = jsonEncode(backupData);

      // Generar nombre de archivo con timestamp
      final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-').split('.')[0];
      final fileName = 'backup_pago_facturas_$timestamp.json';

      if (kIsWeb) {
        // En web, crear un blob y compartir
        final bytes = utf8.encode(jsonString);
        final xFile = XFile.fromData(
          Uint8List.fromList(bytes),
          name: fileName,
          mimeType: 'application/json',
        );
        await Share.shareXFiles([xFile], text: 'Backup de Pago de Facturas');
        await _saveLastBackupInfo();
        return true;
      } else {
        // En móvil, guardar temporalmente y compartir
        final directory = await getTemporaryDirectory();
        final filePath = '${directory.path}/$fileName';
        final file = File(filePath);
        await file.writeAsString(jsonString);

        final result = await Share.shareXFiles(
          [XFile(filePath)],
          text: 'Backup de Pago de Facturas',
        );

        if (result.status == ShareResultStatus.success) {
          await _saveLastBackupInfo();
        }

        return result.status == ShareResultStatus.success;
      }
    } catch (e) {
      return false;
    }
  }

  /// Importa datos desde un archivo de backup
  Future<BackupImportResult> importBackupFromFile() async {
    try {
      // Usar file_picker para seleccionar archivo
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
        withData: kIsWeb, // En web necesitamos los bytes
      );

      if (result == null || result.files.isEmpty) {
        return BackupImportResult(success: false, message: 'No se seleccionó ningún archivo');
      }

      final file = result.files.first;
      String jsonString;

      if (kIsWeb) {
        // En web, leer desde bytes
        if (file.bytes == null) {
          return BackupImportResult(success: false, message: 'No se pudo leer el archivo');
        }
        jsonString = utf8.decode(file.bytes!);
      } else {
        // En móvil, leer desde path
        if (file.path == null) {
          return BackupImportResult(success: false, message: 'No se pudo acceder al archivo');
        }
        final ioFile = File(file.path!);
        jsonString = await ioFile.readAsString();
      }

      // Parsear y validar JSON
      final Map<String, dynamic> backupData = jsonDecode(jsonString);
      final validation = _validateBackupData(backupData);
      
      if (!validation.isValid) {
        return BackupImportResult(
          success: false,
          message: 'Archivo de backup inválido: ${validation.error}',
        );
      }

      // Restaurar datos
      await _restoreBackupData(backupData);

      return BackupImportResult(
        success: true,
        message: 'Backup restaurado correctamente',
        tablesCount: (backupData['tables'] as List?)?.length ?? 0,
        clientsCount: (backupData['clients'] as List?)?.length ?? 0,
      );
    } catch (e) {
      return BackupImportResult(
        success: false,
        message: 'Error al importar backup: $e',
      );
    }
  }

  /// Crea el mapa de datos para el backup
  Future<Map<String, dynamic>> _createBackupData() async {
    final settings = await _settings.load();
    
    return {
      'version': '1.0',
      'timestamp': DateTime.now().toIso8601String(),
      'app': 'Pago de Facturas',
      'data': {
        'settings': settings.toJson(),
        'clients': _storage.getJsonList(LocalStorageService.keyClients),
        'tables': _storage.getJsonList(LocalStorageService.keyTables),
        'rows': _storage.getJsonList(LocalStorageService.keyRows),
        'advance_payments': _storage.getString('advance_payments') ?? '[]',
        'saldo_usages': _storage.getString('saldo_usages') ?? '[]',
        'partial_payments': _storage.getString('partial_payments') ?? '[]',
      },
    };
  }

  /// Valida la estructura del backup
  _BackupValidation _validateBackupData(Map<String, dynamic> data) {
    if (!data.containsKey('version')) {
      return _BackupValidation(isValid: false, error: 'Falta versión del backup');
    }
    if (!data.containsKey('app') || data['app'] != 'Pago de Facturas') {
      return _BackupValidation(isValid: false, error: 'Este backup no pertenece a esta aplicación');
    }
    if (!data.containsKey('data')) {
      return _BackupValidation(isValid: false, error: 'Datos del backup no encontrados');
    }
    return _BackupValidation(isValid: true);
  }

  /// Restaura los datos desde el backup
  Future<void> _restoreBackupData(Map<String, dynamic> backupData) async {
    final data = backupData['data'] as Map<String, dynamic>;

    // Restaurar clientes
    if (data.containsKey('clients')) {
      await _storage.setJsonList(
        LocalStorageService.keyClients,
        (data['clients'] as List).cast<Map<String, dynamic>>(),
      );
    }

    // Restaurar tablas
    if (data.containsKey('tables')) {
      await _storage.setJsonList(
        LocalStorageService.keyTables,
        (data['tables'] as List).cast<Map<String, dynamic>>(),
      );
    }

    // Restaurar filas
    if (data.containsKey('rows')) {
      await _storage.setJsonList(
        LocalStorageService.keyRows,
        (data['rows'] as List).cast<Map<String, dynamic>>(),
      );
    }

    // Restaurar pagos adelantados
    if (data.containsKey('advance_payments')) {
      await _storage.setString('advance_payments', data['advance_payments'] as String);
    }

    // Restaurar usos de saldo
    if (data.containsKey('saldo_usages')) {
      await _storage.setString('saldo_usages', data['saldo_usages'] as String);
    }

    // Restaurar pagos parciales
    if (data.containsKey('partial_payments')) {
      await _storage.setString('partial_payments', data['partial_payments'] as String);
    }

    // Restaurar configuraciones (opcional, para no sobrescribir PIN)
    if (data.containsKey('settings')) {
      final settingsData = data['settings'] as Map<String, dynamic>;
      // Remover PIN del backup por seguridad
      settingsData.remove('pinHash');
      // Aquí podrías decidir qué configuraciones restaurar
    }

    // Recargar datos en servicios
    await _advancePaymentService.loadAll();
  }

  /// Sincronización con Google Drive (subir)
  Future<CloudSyncResult> syncToCloud() async {
    try {
      if (!_driveService.isSignedIn) {
        return CloudSyncResult(
          success: false,
          message: 'Debes conectarte a Google Drive primero',
        );
      }

      final backupData = await _createBackupData();
      final result = await _driveService.uploadBackup(backupData);

      if (result.success) {
        await _saveLastCloudSyncInfo();
      }

      return CloudSyncResult(
        success: result.success,
        message: result.message,
        lastSyncTime: result.uploadTime,
      );
    } catch (e) {
      return CloudSyncResult(
        success: false,
        message: 'Error al sincronizar con Google Drive: $e',
      );
    }
  }

  /// Sincronización con Google Drive (descargar)
  Future<CloudSyncResult> syncFromCloud() async {
    try {
      if (!_driveService.isSignedIn) {
        return CloudSyncResult(
          success: false,
          message: 'Debes conectarte a Google Drive primero',
        );
      }

      final result = await _driveService.downloadBackup();

      if (result.success && result.backupData != null) {
        // Validar datos
        final validation = _validateBackupData(result.backupData!);
        if (!validation.isValid) {
          return CloudSyncResult(
            success: false,
            message: 'Backup inválido en Google Drive: ${validation.error}',
          );
        }

        // Restaurar datos
        await _restoreBackupData(result.backupData!);
        await _saveLastCloudSyncInfo();

        return CloudSyncResult(
          success: true,
          message: result.message,
          lastSyncTime: DateTime.now(),
        );
      }

      return CloudSyncResult(
        success: false,
        message: result.message,
      );
    } catch (e) {
      return CloudSyncResult(
        success: false,
        message: 'Error al descargar desde Google Drive: $e',
      );
    }
  }

  /// Obtiene información sobre el último backup
  Future<BackupInfo?> getLastBackupInfo() async {
    try {
      final lastBackupTime = _storage.getString('last_backup_time');
      final lastCloudSyncTime = _storage.getString('last_cloud_sync_time');
      
      DateTime? backupDate;
      DateTime? cloudSyncDate;
      
      if (lastBackupTime != null) {
        backupDate = DateTime.parse(lastBackupTime);
      }
      
      if (lastCloudSyncTime != null) {
        cloudSyncDate = DateTime.parse(lastCloudSyncTime);
      }

      if (backupDate == null && cloudSyncDate == null) return null;

      return BackupInfo(
        lastBackupDate: backupDate ?? cloudSyncDate!,
        lastCloudSyncDate: cloudSyncDate,
        isCloudEnabled: _driveService.isSignedIn,
        autoBackupEnabled: false,
      );
    } catch (e) {
      return null;
    }
  }

  /// Guarda la información del último backup local
  Future<void> _saveLastBackupInfo() async {
    await _storage.setString('last_backup_time', DateTime.now().toIso8601String());
  }

  /// Guarda la información de la última sincronización con la nube
  Future<void> _saveLastCloudSyncInfo() async {
    await _storage.setString('last_cloud_sync_time', DateTime.now().toIso8601String());
  }
}

/// Resultado de importación de backup
class BackupImportResult {
  final bool success;
  final String message;
  final int? tablesCount;
  final int? clientsCount;

  BackupImportResult({
    required this.success,
    required this.message,
    this.tablesCount,
    this.clientsCount,
  });
}

/// Resultado de sincronización con la nube
class CloudSyncResult {
  final bool success;
  final String message;
  final DateTime? lastSyncTime;

  CloudSyncResult({
    required this.success,
    required this.message,
    this.lastSyncTime,
  });
}

/// Información sobre el backup
class BackupInfo {
  final DateTime lastBackupDate;
  final DateTime? lastCloudSyncDate;
  final bool isCloudEnabled;
  final bool autoBackupEnabled;

  BackupInfo({
    required this.lastBackupDate,
    this.lastCloudSyncDate,
    required this.isCloudEnabled,
    required this.autoBackupEnabled,
  });
}

class _BackupValidation {
  final bool isValid;
  final String? error;

  _BackupValidation({required this.isValid, this.error});
}
