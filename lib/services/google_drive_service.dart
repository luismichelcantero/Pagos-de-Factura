import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:http/http.dart' as http;

/// Servicio para integración con Google Drive
class GoogleDriveService {
  static const _backupFileName = 'pago_facturas_backup.json';
  static const _backupFolderName = 'PagoFacturasBackups';
  
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: [drive.DriveApi.driveFileScope],
  );

  GoogleSignInAccount? _currentUser;
  drive.DriveApi? _driveApi;

  /// Verifica si el usuario está conectado a Google
  bool get isSignedIn => _currentUser != null;

  /// Obtiene el usuario actual
  GoogleSignInAccount? get currentUser => _currentUser;

  /// Inicializa el servicio y verifica si hay una sesión activa
  Future<void> initialize() async {
    try {
      // Intentar iniciar sesión silenciosamente
      _currentUser = await _googleSignIn.signInSilently();
      if (_currentUser != null) {
        await _initializeDriveApi();
      }
    } catch (e) {
    }
  }

  /// Inicia sesión con Google
  Future<GoogleSignInResult> signIn() async {
    try {
      _currentUser = await _googleSignIn.signIn();
      if (_currentUser == null) {
        return GoogleSignInResult(
          success: false,
          message: 'Inicio de sesión cancelado',
        );
      }

      await _initializeDriveApi();

      return GoogleSignInResult(
        success: true,
        message: 'Conectado como ${_currentUser!.email}',
        userEmail: _currentUser!.email,
      );
    } catch (e) {
      return GoogleSignInResult(
        success: false,
        message: 'Error al conectar con Google: $e',
      );
    }
  }

  /// Cierra sesión de Google
  Future<void> signOut() async {
    try {
      await _googleSignIn.signOut();
      _currentUser = null;
      _driveApi = null;
    } catch (e) {
    }
  }

  /// Inicializa la API de Drive con las credenciales del usuario
  Future<void> _initializeDriveApi() async {
    try {
      final authHeaders = await _googleSignIn.authenticatedClient();
      if (authHeaders == null) {
        throw Exception('No se pudo obtener cliente autenticado');
      }
      _driveApi = drive.DriveApi(authHeaders);
    } catch (e) {
      rethrow;
    }
  }

  /// Sube un backup a Google Drive
  Future<DriveUploadResult> uploadBackup(Map<String, dynamic> backupData) async {
    if (!isSignedIn || _driveApi == null) {
      return DriveUploadResult(
        success: false,
        message: 'No estás conectado a Google Drive',
      );
    }

    try {
      // Buscar o crear carpeta de backups
      final folderId = await _getOrCreateBackupFolder();

      // Convertir datos a JSON
      final jsonString = jsonEncode(backupData);
      final bytes = utf8.encode(jsonString);

      // Buscar si ya existe un backup
      final existingFileId = await _findBackupFile(folderId);

      if (existingFileId != null) {
        // Actualizar archivo existente
        final media = drive.Media(
          Stream.value(bytes),
          bytes.length,
          contentType: 'application/json',
        );

        await _driveApi!.files.update(
          drive.File(),
          existingFileId,
          uploadMedia: media,
        );
      } else {
        // Crear nuevo archivo
        final driveFile = drive.File()
          ..name = _backupFileName
          ..parents = [folderId]
          ..mimeType = 'application/json';

        final media = drive.Media(
          Stream.value(bytes),
          bytes.length,
          contentType: 'application/json',
        );

        await _driveApi!.files.create(
          driveFile,
          uploadMedia: media,
        );
      }

      return DriveUploadResult(
        success: true,
        message: 'Backup guardado en Google Drive',
        uploadTime: DateTime.now(),
      );
    } catch (e) {
      return DriveUploadResult(
        success: false,
        message: 'Error al subir backup: $e',
      );
    }
  }

  /// Descarga el backup desde Google Drive
  Future<DriveDownloadResult> downloadBackup() async {
    if (!isSignedIn || _driveApi == null) {
      return DriveDownloadResult(
        success: false,
        message: 'No estás conectado a Google Drive',
      );
    }

    try {
      // Buscar carpeta de backups
      final folderId = await _getOrCreateBackupFolder();

      // Buscar archivo de backup
      final fileId = await _findBackupFile(folderId);
      if (fileId == null) {
        return DriveDownloadResult(
          success: false,
          message: 'No se encontró ningún backup en Google Drive',
        );
      }

      // Descargar archivo
      final media = await _driveApi!.files.get(
        fileId,
        downloadOptions: drive.DownloadOptions.fullMedia,
      ) as drive.Media;

      final dataBytes = <int>[];
      await for (var chunk in media.stream) {
        dataBytes.addAll(chunk);
      }

      final jsonString = utf8.decode(dataBytes);
      final backupData = jsonDecode(jsonString) as Map<String, dynamic>;

      return DriveDownloadResult(
        success: true,
        message: 'Backup descargado de Google Drive',
        backupData: backupData,
      );
    } catch (e) {
      return DriveDownloadResult(
        success: false,
        message: 'Error al descargar backup: $e',
      );
    }
  }

  /// Busca o crea la carpeta de backups
  Future<String> _getOrCreateBackupFolder() async {
    try {
      // Buscar carpeta existente
      final query = "name='$_backupFolderName' and mimeType='application/vnd.google-apps.folder' and trashed=false";
      final fileList = await _driveApi!.files.list(
        q: query,
        spaces: 'drive',
        $fields: 'files(id, name)',
      );

      if (fileList.files != null && fileList.files!.isNotEmpty) {
        return fileList.files!.first.id!;
      }

      // Crear nueva carpeta
      final folder = drive.File()
        ..name = _backupFolderName
        ..mimeType = 'application/vnd.google-apps.folder';

      final createdFolder = await _driveApi!.files.create(folder);
      return createdFolder.id!;
    } catch (e) {
      rethrow;
    }
  }

  /// Busca el archivo de backup en la carpeta especificada
  Future<String?> _findBackupFile(String folderId) async {
    try {
      final query = "name='$_backupFileName' and '$folderId' in parents and trashed=false";
      final fileList = await _driveApi!.files.list(
        q: query,
        spaces: 'drive',
        $fields: 'files(id, name)',
      );

      if (fileList.files != null && fileList.files!.isNotEmpty) {
        return fileList.files!.first.id;
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// Obtiene información del último backup en Drive
  Future<DriveBackupInfo?> getBackupInfo() async {
    if (!isSignedIn || _driveApi == null) return null;

    try {
      final folderId = await _getOrCreateBackupFolder();
      final fileId = await _findBackupFile(folderId);
      
      if (fileId == null) return null;

      final file = await _driveApi!.files.get(
        fileId,
        $fields: 'modifiedTime, size',
      ) as drive.File;

      return DriveBackupInfo(
        lastModified: file.modifiedTime ?? DateTime.now(),
        sizeBytes: int.tryParse(file.size ?? '0') ?? 0,
      );
    } catch (e) {
      return null;
    }
  }
}

/// Resultado de inicio de sesión
class GoogleSignInResult {
  final bool success;
  final String message;
  final String? userEmail;

  GoogleSignInResult({
    required this.success,
    required this.message,
    this.userEmail,
  });
}

/// Resultado de subida a Drive
class DriveUploadResult {
  final bool success;
  final String message;
  final DateTime? uploadTime;

  DriveUploadResult({
    required this.success,
    required this.message,
    this.uploadTime,
  });
}

/// Resultado de descarga desde Drive
class DriveDownloadResult {
  final bool success;
  final String message;
  final Map<String, dynamic>? backupData;

  DriveDownloadResult({
    required this.success,
    required this.message,
    this.backupData,
  });
}

/// Información del backup en Drive
class DriveBackupInfo {
  final DateTime lastModified;
  final int sizeBytes;

  DriveBackupInfo({
    required this.lastModified,
    required this.sizeBytes,
  });

  String get formattedSize {
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) return '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
