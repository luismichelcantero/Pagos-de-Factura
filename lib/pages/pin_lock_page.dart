import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:pago_de_facturas/services/pin_lock_state.dart';

class PinLockOverlay extends StatefulWidget {
  final Widget? child;
  const PinLockOverlay({super.key, this.child});

  @override
  State<PinLockOverlay> createState() => _PinLockOverlayState();
}

class _PinLockOverlayState extends State<PinLockOverlay> {
  final _pinCtrl = TextEditingController();
  bool _submitting = false;
  bool _biometricSubmitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Auto-trigger biometric authentication if enabled
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final state = context.read<PinLockState>();
      if (state.enabled && !state.unlocked && state.biometricEnabled && state.biometricAvailable) {
        _unlockWithBiometric(state);
      }
    });
  }

  @override
  void dispose() {
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _unlock(PinLockState state) async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final ok = await state.unlock(_pinCtrl.text);
      if (!ok) setState(() => _error = 'PIN incorrecto');
    } catch (e) {
      setState(() => _error = 'No se pudo verificar el PIN');
    } finally {
      setState(() => _submitting = false);
    }
  }

  Future<void> _unlockWithBiometric(PinLockState state) async {
    setState(() {
      _biometricSubmitting = true;
      _error = null;
    });
    try {
      await state.unlockWithBiometric();
    } catch (e) {
    } finally {
      if (mounted) setState(() => _biometricSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<PinLockState>();
    if (!state.initialized) {
      return Stack(children: [
        if (widget.child != null) widget.child!,
        const ColoredBox(color: Colors.black54, child: Center(child: CircularProgressIndicator()))
      ]);
    }
    if (!state.enabled || state.unlocked) {
      return widget.child ?? const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.lock_outline, size: 64, color: theme.colorScheme.primary),
                  const SizedBox(height: 16),
                  Text('App bloqueada', style: theme.textTheme.titleLarge),
                  const SizedBox(height: 8),
                  Text('Introduce tu PIN para continuar', style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _pinCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: false),
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(8)],
                    obscureText: true,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.pin_outlined),
                      labelText: 'PIN',
                      errorText: _error,
                    ),
                    onSubmitted: (_) => _unlock(state),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _submitting ? null : () => _unlock(state),
                      child: _submitting ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Desbloquear'),
                    ),
                  ),
                  if (state.biometricEnabled && state.biometricAvailable) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _biometricSubmitting ? null : () => _unlockWithBiometric(state),
                      icon: _biometricSubmitting
                          ? const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.fingerprint),
                      label: const Text('Usar huella digital'),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Text(
                    'Si olvidaste tu PIN, reinstala la app o borra los datos locales.',
                    style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
