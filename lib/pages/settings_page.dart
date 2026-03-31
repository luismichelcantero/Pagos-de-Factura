import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:pago_de_facturas/models/app_settings.dart';
import 'package:pago_de_facturas/services/local_storage_service.dart';
import 'package:pago_de_facturas/services/settings_service.dart';
import 'package:pago_de_facturas/services/pin_lock_state.dart';
import 'package:pago_de_facturas/services/backup_service.dart';
import 'package:pago_de_facturas/services/advance_payment_service.dart';
import 'package:pago_de_facturas/services/biometric_service.dart';
import 'package:pago_de_facturas/services/google_drive_service.dart';
import 'package:pago_de_facturas/theme.dart';
import 'package:pago_de_facturas/widgets/app_top_bar.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final SettingsService _settingsService;
  late final BackupService _backupService;
  late final BiometricService _biometricService;
  late final GoogleDriveService _driveService;
  AppSettings _settings = AppSettings.defaults();
  bool _loading = true;
  bool _backupLoading = false;
  bool _biometricAvailable = false;
  String _appVersion = '';
  BackupInfo? _lastBackupInfo;

  // Controllers
  final _nameCtrl = TextEditingController();
  final _rateCtrl = TextEditingController();
  final _percentCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final storage = context.read<LocalStorageService>();
    _settingsService = SettingsService(storage);
    _driveService = GoogleDriveService();
    _backupService = BackupService(
      storage,
      _settingsService,
      context.read<AdvancePaymentService>(),
      _driveService,
    );
    _biometricService = BiometricService();
    _load();
  }

  Future<void> _load() async {
    try {
      await _driveService.initialize();
      final s = await _settingsService.load();
      final info = await PackageInfo.fromPlatform();
      final backupInfo = await _backupService.getLastBackupInfo();
      final bioAvailable = await _biometricService.isBiometricAvailable();
      setState(() {
        _settings = s;
        _nameCtrl.text = s.exportDisplayName;
        _rateCtrl.text = s.defaultCupRate.toStringAsFixed(0);
        _percentCtrl.text = s.defaultPercent.toStringAsFixed(0);
        _appVersion = '${info.version}+${info.buildNumber}';
        _lastBackupInfo = backupInfo;
        _biometricAvailable = bioAvailable;
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
    }
  }

  Future<void> _save(AppSettings next) async {
    setState(() => _settings = next.copyWith(updatedAt: DateTime.now()));
    await _settingsService.save(_settings);
  }

  Future<void> _resetDefaults() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Restaurar ajustes'),
        content: const Text('Se restaurarán los valores por defecto. ¿Continuar?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Restaurar')),
        ],
      ),
    );
    if (ok == true) {
      await _settingsService.resetToDefaults();
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ajustes restaurados')));
    }
  }

  Future<void> _clearHistory() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Limpiar historial'),
        content: const Text('Se eliminarán todas las tablas y sus filas. Esta acción no se puede deshacer.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Eliminar')),
        ],
      ),
    );
    if (ok == true) {
      try {
        final storage = context.read<LocalStorageService>();
        await storage.setJsonList(LocalStorageService.keyTables, const []);
        await storage.setJsonList(LocalStorageService.keyRows, const []);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Historial limpiado')));
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No se pudo limpiar. Intenta nuevamente.')));
      }
    }
  }

  Future<void> _promptSetPin() async {
    final result = await showModalBottomSheet<_PinResult>(
      context: context,
      isScrollControlled: true,
      builder: (c) => const _PinSheet(mode: _PinMode.setNew),
    );
    if (result == null || result.pin == null) return;
    final pin = result.pin!;
    await _settingsService.setPin(pin);
    final next = _settings.copyWith(pinEnabled: true, updatedAt: DateTime.now());
    await _save(next);
    if (!mounted) return;
    context.read<PinLockState>().onSettingsChanged(next);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PIN configurado')));
  }

  Future<void> _promptDisablePin() async {
    final result = await showModalBottomSheet<_PinResult>(
      context: context,
      isScrollControlled: true,
      builder: (c) => const _PinSheet(mode: _PinMode.verifyOnly),
    );
    if (result == null || result.pin == null) return;
    final ok = await _settingsService.verifyPin(result.pin!);
    if (!ok) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PIN incorrecto. No se desactivó.')));
      return;
    }
    await _settingsService.clearPin();
    final next = _settings.copyWith(pinEnabled: false, updatedAt: DateTime.now());
    await _save(next);
    if (!mounted) return;
    context.read<PinLockState>().onSettingsChanged(next);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Protección por PIN desactivada')));
  }

  Future<void> _promptChangePin() async {
    final verified = await showModalBottomSheet<_PinResult>(
      context: context,
      isScrollControlled: true,
      builder: (c) => const _PinSheet(mode: _PinMode.verifyOnly),
    );
    if (verified == null || verified.pin == null) return;
    final ok = await _settingsService.verifyPin(verified.pin!);
    if (!ok) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PIN actual incorrecto')));
      return;
    }
    final newPin = await showModalBottomSheet<_PinResult>(
      context: context,
      isScrollControlled: true,
      builder: (c) => const _PinSheet(mode: _PinMode.setNew),
    );
    if (newPin == null || newPin.pin == null) return;
    await _settingsService.setPin(newPin.pin!);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PIN cambiado correctamente')));
  }

  Future<void> _exportBackup() async {
    setState(() => _backupLoading = true);
    try {
      final filePath = await _backupService.exportBackupToFile();
      if (!mounted) return;
      if (filePath != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backup guardado en: ${filePath.split('/').last}')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo guardar el backup. Intenta compartir.')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Error al exportar backup')),
      );
    } finally {
      if (mounted) setState(() => _backupLoading = false);
    }
  }

  Future<void> _shareBackup() async {
    setState(() => _backupLoading = true);
    try {
      final success = await _backupService.shareBackup();
      if (!mounted) return;
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Backup compartido correctamente')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo compartir el backup')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Error al compartir backup')),
      );
    } finally {
      if (mounted) setState(() => _backupLoading = false);
    }
  }

  Future<void> _importBackup() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Importar backup'),
        content: const Text('Se reemplazarán todos los datos actuales con los del backup. ¿Continuar?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Importar')),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _backupLoading = true);
    try {
      final result = await _backupService.importBackupFromFile();
      if (!mounted) return;
      
      if (result.success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${result.message}\n${result.tablesCount ?? 0} tablas, ${result.clientsCount ?? 0} clientes'),
            duration: const Duration(seconds: 4),
          ),
        );
        // Recargar datos
        await _load();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result.message)),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Error al importar backup')),
      );
    } finally {
      if (mounted) setState(() => _backupLoading = false);
    }
  }

  String _formatBackupDate(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);
    
    if (diff.inMinutes < 1) return 'Hace un momento';
    if (diff.inHours < 1) return 'Hace ${diff.inMinutes} min';
    if (diff.inDays < 1) return 'Hace ${diff.inHours} horas';
    if (diff.inDays < 7) return 'Hace ${diff.inDays} días';
    
    return '${date.day}/${date.month}/${date.year}';
  }

  Future<void> _connectDrive() async {
    setState(() => _backupLoading = true);
    try {
      final result = await _driveService.signIn();
      if (!mounted) return;
      
      if (result.success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result.message)),
        );
        await _load();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result.message)),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Error al conectar con Google Drive')),
      );
    } finally {
      if (mounted) setState(() => _backupLoading = false);
    }
  }

  Future<void> _disconnectDrive() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Desconectar Google Drive'),
        content: const Text('¿Deseas desconectar tu cuenta de Google Drive?\n\nLos backups guardados en Drive no se eliminarán.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Desconectar')),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _backupLoading = true);
    try {
      await _driveService.signOut();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Desconectado de Google Drive')),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Error al desconectar')),
      );
    } finally {
      if (mounted) setState(() => _backupLoading = false);
    }
  }

  Future<void> _syncToCloud() async {
    setState(() => _backupLoading = true);
    try {
      final result = await _backupService.syncToCloud();
      if (!mounted) return;
      
      if (result.success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result.message), duration: const Duration(seconds: 3)),
        );
        await _load();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result.message)),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Error al sincronizar con la nube')),
      );
    } finally {
      if (mounted) setState(() => _backupLoading = false);
    }
  }

  Future<void> _syncFromCloud() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Descargar backup'),
        content: const Text('Se reemplazarán todos los datos actuales con los del backup en Google Drive. ¿Continuar?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Descargar')),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _backupLoading = true);
    try {
      final result = await _backupService.syncFromCloud();
      if (!mounted) return;
      
      if (result.success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result.message), duration: const Duration(seconds: 3)),
        );
        await _load();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result.message)),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Error al descargar desde la nube')),
      );
    } finally {
      if (mounted) setState(() => _backupLoading = false);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _rateCtrl.dispose();
    _percentCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: const AppTopBar(title: 'Ajustes', showBack: true),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _SectionCard(
                  icon: Icons.tune,
                  title: 'Ajustes generales',
                  child: Column(children: [
                    _LabeledField(
                      icon: Icons.badge_outlined,
                      label: 'Nombre para exportaciones',
                      controller: _nameCtrl,
                      hint: 'Ej.: Mi Negocio',
                      onChanged: (v) => _save(_settings.copyWith(exportDisplayName: v)),
                    ),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _settings.dateFormat,
                          decoration: const InputDecoration(labelText: 'Formato de fecha'),
                          items: const [
                            DropdownMenuItem(value: 'dd/MM/yyyy', child: Text('DD/MM/YYYY')),
                            DropdownMenuItem(value: 'MM/dd/yyyy', child: Text('MM/DD/YYYY')),
                            DropdownMenuItem(value: 'yyyy-MM-dd', child: Text('YYYY-MM-DD')),
                          ],
                          onChanged: (v) => _save(_settings.copyWith(dateFormat: v ?? 'dd/MM/yyyy')),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          enabled: false,
                          initialValue: 'Español',
                          decoration: const InputDecoration(labelText: 'Idioma (informativo)'),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 12),
                    TextFormField(
                      enabled: false,
                      initialValue: DateTime.now().timeZoneName,
                      decoration: const InputDecoration(
                        labelText: 'Zona horaria (automática)',
                        prefixIcon: Icon(Icons.schedule),
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: 16),
                _SectionCard(
                  icon: Icons.lock_outline,
                  title: 'Seguridad',
                  child: Column(children: [
                    SwitchListTile.adaptive(
                      value: _settings.pinEnabled,
                      title: const Text('Proteger con PIN'),
                      contentPadding: EdgeInsets.zero,
                      onChanged: (v) async {
                        if (v) {
                          await _promptSetPin();
                        } else {
                          await _promptDisablePin();
                        }
                      },
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.pin_outlined),
                      title: const Text('Cambiar PIN'),
                      subtitle: const Text('Requiere PIN actual'),
                      enabled: _settings.pinEnabled,
                      onTap: _settings.pinEnabled ? _promptChangePin : null,
                    ),
                    const Divider(height: 24),
                    SwitchListTile.adaptive(
                      value: _settings.biometricEnabled,
                      title: const Text('Desbloqueo biométrico'),
                      subtitle: Text(
                        _biometricAvailable
                            ? 'Usar huella digital o Face ID'
                            : 'No disponible en este dispositivo',
                      ),
                      contentPadding: EdgeInsets.zero,
                      secondary: const Icon(Icons.fingerprint),
                      onChanged: (_settings.pinEnabled && _biometricAvailable)
                          ? (v) async {
                              await _save(_settings.copyWith(biometricEnabled: v));
                              if (!mounted) return;
                              await context.read<PinLockState>().onSettingsChanged(_settings.copyWith(biometricEnabled: v));
                            }
                          : null,
                    ),
                  ]),
                ),
                const SizedBox(height: 16),
                _SectionCard(
                  icon: Icons.paid_outlined,
                  title: 'Moneda y cálculos',
                  child: Column(children: [
                    Row(children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _settings.primaryCurrency,
                          decoration: const InputDecoration(labelText: 'Moneda principal'),
                          items: const [
                            DropdownMenuItem(value: 'CUP', child: Text('CUP')),
                            DropdownMenuItem(value: 'USD', child: Text('USD')),
                          ],
                          onChanged: (v) => _save(_settings.copyWith(primaryCurrency: v ?? 'CUP')),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SwitchListTile.adaptive(
                          value: _settings.allowBothCurrencies,
                          title: const Text('Permitir CUP y USD'),
                          contentPadding: EdgeInsets.zero,
                          onChanged: (v) => _save(_settings.copyWith(allowBothCurrencies: v)),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(
                        child: _LabeledField(
                          icon: Icons.currency_exchange,
                          label: 'Tasa CUP por defecto',
                          controller: _rateCtrl,
                          hint: '487',
                          keyboardType: const TextInputType.numberWithOptions(decimal: false),
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          onChanged: (v) {
                            final rate = double.tryParse(v) ?? _settings.defaultCupRate;
                            _save(_settings.copyWith(defaultCupRate: rate));
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _LabeledField(
                          icon: Icons.percent,
                          label: 'Porcentaje por defecto',
                          controller: _percentCtrl,
                          hint: '6',
                          suffixText: '%',
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                          onChanged: (v) {
                            final normalized = v.replaceAll(',', '.');
                            final p = double.tryParse(normalized) ?? _settings.defaultPercent;
                            _save(_settings.copyWith(defaultPercent: p));
                          },
                        ),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'La tasa y el porcentaje pueden cambiarse por cada tabla',
                        style: Theme.of(context).textTheme.bodySmall?.withColor(Theme.of(context).colorScheme.onSurfaceVariant),
                      ),
                    )
                  ]),
                ),
                const SizedBox(height: 16),
                _SectionCard(
                  icon: Icons.table_chart_outlined,
                  title: 'Tablas de pagos',
                  child: Column(children: [
                    SwitchListTile.adaptive(
                      value: _settings.autocompleteTableNameWithClient,
                      title: const Text('Autocompletar nombre con cliente'),
                      contentPadding: EdgeInsets.zero,
                      onChanged: (v) => _save(_settings.copyWith(autocompleteTableNameWithClient: v)),
                    ),
                    SwitchListTile.adaptive(
                      value: _settings.rememberLastPaymentType,
                      title: const Text('Recordar último tipo de pago'),
                      contentPadding: EdgeInsets.zero,
                      onChanged: (v) => _save(_settings.copyWith(rememberLastPaymentType: v)),
                    ),
                    SwitchListTile.adaptive(
                      value: _settings.autoCreateFirstRow,
                      title: const Text('Crear una fila automáticamente'),
                      contentPadding: EdgeInsets.zero,
                      onChanged: (v) => _save(_settings.copyWith(autoCreateFirstRow: v)),
                    ),
                  ]),
                ),
                const SizedBox(height: 16),
                _SectionCard(
                  icon: Icons.history_outlined,
                  title: 'Historial',
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SwitchListTile.adaptive(
                      value: _settings.dedupeHistory,
                      title: const Text('Evitar registros duplicados (recomendado)'),
                      contentPadding: EdgeInsets.zero,
                      onChanged: (v) => _save(_settings.copyWith(dedupeHistory: v)),
                    ),
                    SwitchListTile.adaptive(
                      value: _settings.separateByClient,
                      title: const Text('Separar por cliente'),
                      contentPadding: EdgeInsets.zero,
                      onChanged: (v) => _save(_settings.copyWith(separateByClient: v)),
                    ),
                    SwitchListTile.adaptive(
                      value: _settings.separateByCurrency,
                      title: const Text('Separar por moneda'),
                      contentPadding: EdgeInsets.zero,
                      onChanged: (v) => _save(_settings.copyWith(separateByCurrency: v)),
                    ),
                    SwitchListTile.adaptive(
                      value: _settings.sortByDateDesc,
                      title: const Text('Ordenar por fecha (recientes primero)'),
                      contentPadding: EdgeInsets.zero,
                      onChanged: (v) => _save(_settings.copyWith(sortByDateDesc: v)),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton.icon(
                        onPressed: _clearHistory,
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Limpiar historial'),
                        style: ButtonStyle(backgroundColor: MaterialStatePropertyAll(color.error)),
                      ),
                    )
                  ]),
                ),
                const SizedBox(height: 16),
                _SectionCard(
                  icon: Icons.ios_share_outlined,
                  title: 'Exportación',
                  child: Column(children: [
                    Row(children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _settings.exportFormat,
                          decoration: const InputDecoration(labelText: 'Formato de exportación'),
                          items: const [
                            DropdownMenuItem(value: 'png', child: Text('Imagen PNG (alta calidad)')),
                            DropdownMenuItem(value: 'pdf', child: Text('PDF (alta resolución)')),
                          ],
                          onChanged: (v) => _save(_settings.copyWith(exportFormat: v ?? 'png')),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    SwitchListTile.adaptive(
                      value: _settings.includeLogo,
                      title: const Text('Incluir logo en exportaciones'),
                      contentPadding: EdgeInsets.zero,
                      onChanged: (v) => _save(_settings.copyWith(includeLogo: v)),
                    ),
                    SwitchListTile.adaptive(
                      value: _settings.includeDateAndClient,
                      title: const Text('Incluir fecha y cliente'),
                      contentPadding: EdgeInsets.zero,
                      onChanged: (v) => _save(_settings.copyWith(includeDateAndClient: v)),
                    ),
                    SwitchListTile.adaptive(
                      value: _settings.exportThemeDark,
                      title: const Text('Tema del documento (oscuro por defecto)'),
                      contentPadding: EdgeInsets.zero,
                      onChanged: (v) => _save(_settings.copyWith(exportThemeDark: v)),
                    ),
                  ]),
                ),
                const SizedBox(height: 16),
                _SectionCard(
                  icon: Icons.backup_outlined,
                  title: 'Backup y sincronización',
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (_lastBackupInfo != null) ...[
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.check_circle_outline),
                        title: const Text('Último backup local'),
                        subtitle: Text(
                          _formatBackupDate(_lastBackupInfo!.lastBackupDate),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      if (_lastBackupInfo!.lastCloudSyncDate != null) ...[
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.cloud_done_outlined),
                          title: const Text('Última sincronización con Drive'),
                          subtitle: Text(
                            _formatBackupDate(_lastBackupInfo!.lastCloudSyncDate!),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ],
                      const Divider(),
                    ],
                    Text(
                      'Backup local',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _backupLoading ? null : _exportBackup,
                          icon: const Icon(Icons.save_outlined),
                          label: const Text('Exportar'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _backupLoading ? null : _shareBackup,
                          icon: const Icon(Icons.share_outlined),
                          label: const Text('Compartir'),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _backupLoading ? null : _importBackup,
                        icon: const Icon(Icons.upload_file_outlined),
                        label: const Text('Importar backup'),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Divider(),
                    const SizedBox(height: 8),
                    Row(children: [
                      Text(
                        'Google Drive',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const Spacer(),
                      if (_driveService.isSignedIn)
                        Chip(
                          avatar: const Icon(Icons.check_circle, size: 16),
                          label: const Text('Conectado'),
                          visualDensity: VisualDensity.compact,
                        )
                      else
                        Chip(
                          avatar: const Icon(Icons.cloud_off, size: 16),
                          label: const Text('Desconectado'),
                          visualDensity: VisualDensity.compact,
                        ),
                    ]),
                    if (_driveService.isSignedIn) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Conectado como: ${_driveService.currentUser?.email ?? "Usuario"}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _backupLoading ? null : _syncToCloud,
                            icon: const Icon(Icons.cloud_upload_outlined),
                            label: const Text('Subir'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _backupLoading ? null : _syncFromCloud,
                            icon: const Icon(Icons.cloud_download_outlined),
                            label: const Text('Descargar'),
                          ),
                        ),
                      ]),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _backupLoading ? null : _disconnectDrive,
                          icon: const Icon(Icons.logout),
                          label: const Text('Desconectar'),
                        ),
                      ),
                    ] else ...[
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _backupLoading ? null : _connectDrive,
                          icon: const Icon(Icons.login),
                          label: const Text('Conectar con Google Drive'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(children: [
                          Icon(
                            Icons.info_outline,
                            size: 20,
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Conecta tu cuenta de Google para sincronizar automáticamente tus backups en la nube',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: Theme.of(context).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ]),
                      ),
                    ],
                    if (_backupLoading) ...[
                      const SizedBox(height: 12),
                      const Center(child: CircularProgressIndicator()),
                    ],
                  ]),
                ),
                const SizedBox(height: 16),
                _SectionCard(
                  icon: Icons.palette_outlined,
                  title: 'Apariencia',
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SwitchListTile.adaptive(
                      value: _settings.preferDarkMode,
                      title: const Text('Preferir modo oscuro (por defecto)'),
                      contentPadding: EdgeInsets.zero,
                      onChanged: (v) => _save(_settings.copyWith(preferDarkMode: v)),
                    ),
                    const SizedBox(height: 4),
                    Row(children: [
                      const Icon(Icons.color_lens_outlined, size: 18),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Colores: azul como principal y verde como secundario',
                          style: Theme.of(context).textTheme.bodySmall,
                          overflow: TextOverflow.ellipsis,
                          maxLines: 2,
                          softWrap: true,
                        ),
                      )
                    ]),
                  ]),
                ),
                const SizedBox(height: 16),
                _SectionCard(
                  icon: Icons.settings_backup_restore_outlined,
                  title: 'Sistema',
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _StaticTile(icon: Icons.info_outline, label: 'Versión de la app', value: _appVersion.isEmpty ? '–' : _appVersion),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: _resetDefaults,
                        icon: const Icon(Icons.restore),
                        label: const Text('Restaurar ajustes por defecto'),
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: 8),
                Center(
                  child: Text(
                    'Los cambios se guardan automáticamente',
                    style: Theme.of(context).textTheme.labelSmall?.withColor(color.onSurfaceVariant),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget child;
  const _SectionCard({required this.icon, required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, color: color.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(title, style: Theme.of(context).textTheme.titleLarge?.semiBold),
            )
          ]),
          const SizedBox(height: 12),
          AnimatedSwitcher(duration: const Duration(milliseconds: 200), child: child),
        ]),
      ),
    );
  }
}

class _LabeledField extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? hint;
  final String? suffixText;
  final TextEditingController controller;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;

  const _LabeledField({
    required this.icon,
    required this.label,
    required this.controller,
    this.hint,
    this.suffixText,
    this.keyboardType,
    this.inputFormatters,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon),
        suffixText: suffixText,
      ),
      onChanged: onChanged,
    );
  }
}

class _StaticTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _StaticTile({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
      title: Text(label),
      subtitle: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodyMedium?.withColor(color)),
    );
  }
}

enum _PinMode { setNew, verifyOnly }

class _PinResult {
  final String? pin;
  const _PinResult({this.pin});
}

class _PinSheet extends StatefulWidget {
  final _PinMode mode;
  const _PinSheet({required this.mode});

  @override
  State<_PinSheet> createState() => _PinSheetState();
}

class _PinSheetState extends State<_PinSheet> {
  final _pin1 = TextEditingController();
  final _pin2 = TextEditingController();
  String? _error;
  bool _submitting = false;

  @override
  void dispose() {
    _pin1.dispose();
    _pin2.dispose();
    super.dispose();
  }

  bool _validPin(String v) => v.length >= 4 && v.length <= 8 && RegExp('^\\d+\$').hasMatch(v);

  Future<void> _submit() async {
    setState(() => _submitting = true);
    try {
      if (widget.mode == _PinMode.verifyOnly) {
        final p = _pin1.text;
        if (!_validPin(p)) {
          setState(() => _error = 'PIN inválido');
          return;
        }
        if (!mounted) return;
        Navigator.of(context).pop(_PinResult(pin: p));
      } else {
        final p1 = _pin1.text;
        final p2 = _pin2.text;
        if (!_validPin(p1)) {
          setState(() => _error = 'El PIN debe tener 4-8 dígitos');
          return;
        }
        if (p1 != p2) {
          setState(() => _error = 'Los PIN no coinciden');
          return;
        }
        if (!mounted) return;
        Navigator.of(context).pop(_PinResult(pin: p1));
      }
    } finally {
      setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    final isSet = widget.mode == _PinMode.setNew;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Icon(isSet ? Icons.pin_outlined : Icons.verified_user_outlined),
                const SizedBox(width: 8),
                Text(isSet ? 'Configurar PIN' : 'Verificar PIN', style: Theme.of(context).textTheme.titleLarge?.semiBold),
              ]),
              const SizedBox(height: 12),
              TextField(
                controller: _pin1,
                keyboardType: const TextInputType.numberWithOptions(decimal: false),
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(8)],
                obscureText: true,
                decoration: const InputDecoration(labelText: 'PIN (4-8 dígitos)', prefixIcon: Icon(Icons.pin_outlined)),
              ),
              if (isSet) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _pin2,
                  keyboardType: const TextInputType.numberWithOptions(decimal: false),
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(8)],
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Confirmar PIN', prefixIcon: Icon(Icons.pin_outlined)),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: Theme.of(context).textTheme.bodySmall?.withColor(Theme.of(context).colorScheme.error)),
              ],
              const SizedBox(height: 16),
              Row(children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancelar'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _submitting ? null : _submit,
                    child: Text(isSet ? 'Guardar PIN' : 'Verificar'),
                  ),
                ),
              ])
            ],
          ),
        ),
      ),
    );
  }
}

