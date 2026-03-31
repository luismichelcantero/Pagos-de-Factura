import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:pago_de_facturas/models/advance_payment.dart';
import 'package:pago_de_facturas/services/local_storage_service.dart';
import 'package:uuid/uuid.dart';

const _uuid = Uuid();

/// ⚠️ SERVICIO LEGACY - SOLO PARA COMPATIBILIDAD
/// 
/// Este servicio gestiona adelantos y usos de saldo del sistema antiguo.
/// 
/// IMPORTANTE:
/// - NO USES ESTE SERVICIO PARA CALCULAR BALANCE DEL CLIENTE
/// - El balance oficial del cliente se calcula en ClientLedgerService
/// - Este servicio existe solo para:
///   1. Migración de datos antiguos al ledger
///   2. Mantener compatibilidad con datos legacy
///   3. Soporte de funcionalidades antiguas durante la transición
/// 
/// Para operaciones contables nuevas, usa siempre ClientLedgerService.
class AdvancePaymentService extends ChangeNotifier {
  final LocalStorageService _storage;
  static const _advancePaymentsKey = 'advance_payments';
  static const _saldoUsagesKey = 'saldo_usages';

  List<AdvancePayment> _advancePayments = [];
  List<SaldoUsage> _saldoUsages = [];
  bool _isLoading = false;

  AdvancePaymentService(this._storage);

  List<AdvancePayment> get advancePayments => _advancePayments;
  List<SaldoUsage> get saldoUsages => _saldoUsages;
  bool get isLoading => _isLoading;

  /// Carga todos los pagos adelantados y usos de saldo
  Future<void> loadAll() async {
    _isLoading = true;
    notifyListeners();

    try {
      final advStr = _storage.getString(_advancePaymentsKey);
      final usageStr = _storage.getString(_saldoUsagesKey);

      _advancePayments = AdvancePayment.listFromJsonString(advStr);
      _saldoUsages = SaldoUsage.listFromJsonString(usageStr);

      // Ordenar por fecha descendente (más recientes primero)
      _advancePayments.sort((a, b) => b.date.compareTo(a.date));
      _saldoUsages.sort((a, b) => b.date.compareTo(a.date));
    } catch (e) {
      _advancePayments = [];
      _saldoUsages = [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Calcula el saldo a favor disponible de un cliente por moneda
  double getAvailableBalance(String clientId, {required String currency}) {
    final totalAdvance = _advancePayments
        .where((p) => p.clientId == clientId && p.currency == currency)
        .fold<double>(0.0, (sum, p) => sum + p.amount);

    final totalUsed = _saldoUsages
        .where((u) => u.clientId == clientId && u.currency == currency)
        .fold<double>(0.0, (sum, u) => sum + u.amountUsed);

    return totalAdvance - totalUsed;
  }

  /// Calcula el balance neto de un cliente (saldo a favor - deudas) por moneda
  /// Requiere las tablas y abonos para calcular deudas
  ClientBalance getClientBalance(String clientId, List<dynamic> allTablesRaw, List<dynamic> allPartialPaymentsRaw) {
    // Saldo USD a favor
    final usdAdvance = _advancePayments
        .where((p) => p.clientId == clientId && p.currency == 'USD')
        .fold<double>(0.0, (sum, p) => sum + p.amount);
    final usdUsed = _saldoUsages
        .where((u) => u.clientId == clientId && u.currency == 'USD')
        .fold<double>(0.0, (sum, u) => sum + u.amountUsed);
    
    // Saldo CUP a favor
    final cupAdvance = _advancePayments
        .where((p) => p.clientId == clientId && p.currency == 'CUP')
        .fold<double>(0.0, (sum, p) => sum + p.amount);
    final cupUsed = _saldoUsages
        .where((u) => u.clientId == clientId && u.currency == 'CUP')
        .fold<double>(0.0, (sum, u) => sum + u.amountUsed);

    // Calcular deudas por moneda (tablas con saldo pendiente)
    double usdDebt = 0.0;
    double cupDebt = 0.0;
    
    try {
      for (final tableRaw in allTablesRaw) {
        // Cast dinámico para acceder a propiedades
        final table = tableRaw as dynamic;
        if (table.clientId != clientId) continue;
        
        // Calcular total pagado en esta tabla
        double tablePaidAmount = 0.0;
        for (final paymentRaw in allPartialPaymentsRaw) {
          final payment = paymentRaw as dynamic;
          if (payment.paymentTableId == table.id) {
            tablePaidAmount += (payment.amount as num).toDouble();
          }
        }
        
        // Calcular saldo pendiente
        final isTableCup = table.paymentType.toString().contains('cup');
        final totalToPay = isTableCup 
            ? ((table.totalFinalCup ?? 0.0) as num).toDouble()
            : ((table.totalFinalUsd ?? 0.0) as num).toDouble();
        final pending = totalToPay - tablePaidAmount;
        
        if (pending > 0) {
          if (isTableCup) {
            cupDebt += pending;
          } else {
            usdDebt += pending;
          }
        }
      }
    } catch (e) {
    }

    return ClientBalance(
      usdBalance: (usdAdvance - usdUsed) - usdDebt,
      cupBalance: (cupAdvance - cupUsed) - cupDebt,
    );
  }

  /// Obtiene todos los pagos adelantados de un cliente
  List<AdvancePayment> getAdvancePaymentsByClient(String clientId) =>
      _advancePayments.where((p) => p.clientId == clientId).toList();

  /// Obtiene todos los usos de saldo de un cliente
  List<SaldoUsage> getSaldoUsagesByClient(String clientId) =>
      _saldoUsages.where((u) => u.clientId == clientId).toList();

  /// Agrega un nuevo pago adelantado
  Future<void> addAdvancePayment({
    required String clientId,
    required double amount,
    required String currency,
    required DateTime date,
    String? notes,
  }) async {
    final newPayment = AdvancePayment(
      id: _uuid.v4(),
      clientId: clientId,
      amount: amount,
      currency: currency,
      date: date,
      notes: notes,
      createdAt: DateTime.now(),
    );

    _advancePayments.add(newPayment);
    _advancePayments.sort((a, b) => b.date.compareTo(a.date));

    await _saveAdvancePayments();
    notifyListeners();
  }

  /// Registra el uso de saldo a favor al crear una tabla
  Future<void> useSaldo({
    required String clientId,
    required String paymentTableId,
    required double amountUsed,
    required String currency,
    required DateTime date,
  }) async {
    final usage = SaldoUsage(
      id: _uuid.v4(),
      clientId: clientId,
      paymentTableId: paymentTableId,
      amountUsed: amountUsed,
      currency: currency,
      date: date,
      createdAt: DateTime.now(),
    );

    _saldoUsages.add(usage);
    _saldoUsages.sort((a, b) => b.date.compareTo(a.date));

    await _saveSaldoUsages();
    notifyListeners();
  }

  /// Elimina un pago adelantado
  Future<void> deleteAdvancePayment(String id) async {
    _advancePayments.removeWhere((p) => p.id == id);
    await _saveAdvancePayments();
    notifyListeners();
  }

  Future<void> _saveAdvancePayments() async {
    try {
      final encoded = jsonEncode(_advancePayments.map((p) => p.toJson()).toList());
      await _storage.setString(_advancePaymentsKey, encoded);
    } catch (e) {
    }
  }

  Future<void> _saveSaldoUsages() async {
    try {
      final encoded = jsonEncode(_saldoUsages.map((u) => u.toJson()).toList());
      await _storage.setString(_saldoUsagesKey, encoded);
    } catch (e) {
    }
  }
}

/// Representa el balance neto de un cliente por moneda
class ClientBalance {
  final double usdBalance; // Positivo = a favor, Negativo = deuda
  final double cupBalance; // Positivo = a favor, Negativo = deuda

  const ClientBalance({
    required this.usdBalance,
    required this.cupBalance,
  });

  /// Verifica si hay algún balance (a favor o deuda)
  bool get hasAnyBalance => usdBalance != 0 || cupBalance != 0;
}
