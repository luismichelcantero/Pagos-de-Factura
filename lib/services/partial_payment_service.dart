import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pago_de_facturas/models/partial_payment.dart';

/// ⚠️ SERVICIO LEGACY - SOLO PARA COMPATIBILIDAD
/// 
/// Este servicio gestiona abonos parciales del sistema antiguo.
/// 
/// IMPORTANTE:
/// - NO USES ESTE SERVICIO PARA CALCULAR BALANCE DEL CLIENTE
/// - El balance oficial del cliente se calcula en ClientLedgerService
/// - Este servicio existe solo para:
///   1. Migración de datos antiguos al ledger
///   2. Mantener compatibilidad con datos legacy
///   3. Limpieza de datos huérfanos al eliminar tablas
/// 
/// Para operaciones contables nuevas, usa siempre ClientLedgerService.
class PartialPaymentService extends ChangeNotifier {
  static const String _storageKey = 'partial_payments';
  List<PartialPayment> _payments = [];

  List<PartialPayment> getPaymentsByClient(String clientId) =>
      _payments.where((p) => p.clientId == clientId).toList()
        ..sort((a, b) => a.date.compareTo(b.date));

  List<PartialPayment> getPaymentsByTable(String tableId) =>
      _payments.where((p) => p.paymentTableId == tableId).toList()
        ..sort((a, b) => a.date.compareTo(b.date));

  Future<void> loadPayments() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? data = prefs.getString(_storageKey);
      if (data != null) {
        final List<dynamic> decoded = jsonDecode(data);
        _payments = decoded.map((json) {
          try {
            final payment = PartialPayment.fromJson(json);
            // Filtrar abonos sin tabla vinculada (datos corruptos)
            if (payment.paymentTableId.isEmpty) {
              return null;
            }
            return payment;
          } catch (e) {
            return null;
          }
        }).whereType<PartialPayment>().toList();
        
        // Auto-sanitize corrupted data
        if (_payments.length != decoded.length) {
          await _savePayments();
        }
      }
    } catch (e) {
      _payments = [];
    }
    notifyListeners();
  }

  Future<void> addPayment(PartialPayment payment) async {
    _payments.add(payment);
    await _savePayments();
    notifyListeners();
  }

  Future<void> deletePayment(String id) async {
    _payments.removeWhere((p) => p.id == id);
    await _savePayments();
    notifyListeners();
  }

  Future<void> _savePayments() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String data = jsonEncode(_payments.map((p) => p.toJson()).toList());
      await prefs.setString(_storageKey, data);
    } catch (e) {
    }
  }

  double getTotalByClient(String clientId) =>
      getPaymentsByClient(clientId).fold(0.0, (sum, p) => sum + p.amount);

  double getTotalByTable(String tableId) =>
      getPaymentsByTable(tableId).fold(0.0, (sum, p) => sum + p.amount);

  List<PartialPayment> getAllPayments() =>
      List.unmodifiable(_payments..sort((a, b) => a.date.compareTo(b.date)));
}
