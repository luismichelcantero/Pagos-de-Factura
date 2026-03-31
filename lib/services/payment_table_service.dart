import 'package:flutter/foundation.dart';
import 'package:pago_de_facturas/models/payment_row.dart';
import 'package:pago_de_facturas/models/payment_table.dart';
import 'package:pago_de_facturas/services/local_storage_service.dart';
import 'package:pago_de_facturas/services/client_ledger_service.dart';
import 'package:pago_de_facturas/services/partial_payment_service.dart';
import 'package:pago_de_facturas/utils/id.dart';

/// Servicio para gestión de tablas de pagos
/// Responsable de mantener sincronización contable automática con el ledger del cliente
class PaymentTableService {
  final LocalStorageService storage;
  ClientLedgerService? _ledgerService;
  PartialPaymentService? _partialPaymentService;
  
  PaymentTableService(this.storage);
  
  /// Inyectar el ledger service para sincronización contable automática
  void setLedgerService(ClientLedgerService ledgerService) {
    _ledgerService = ledgerService;
  }
  
  /// Inyectar el servicio de abonos parciales (legacy) para limpieza al eliminar tablas
  void setPartialPaymentService(PartialPaymentService partialPaymentService) {
    _partialPaymentService = partialPaymentService;
  }

  // Tables
  Future<List<PaymentTableModel>> getAllTables() async {
    final maps = storage.getJsonList(LocalStorageService.keyTables);
    return maps.map(PaymentTableModel.fromJson).toList();
  }

  Future<void> _saveTables(List<PaymentTableModel> items) async {
    await storage.setJsonList(LocalStorageService.keyTables,
        items.map((e) => e.toJson()).toList());
  }

  Future<PaymentTableModel> createTable({
    required String clientId,
    required String tableName,
    required DateTime date,
    required PaymentType paymentType,
    required double percentApplied,
    double? cupRateApplied,
  }) async {
    final all = await getAllTables();
    final model = PaymentTableModel(
      id: IdGen.newId(),
      clientId: clientId,
      tableName: tableName,
      date: date,
      paymentType: paymentType,
      percentApplied: percentApplied,
      cupRateApplied: cupRateApplied,
      totalBaseUsd: 0,
      totalPlusPercentUsd: 0,
      totalFinalCup: paymentType == PaymentType.cup ? 0 : null,
      totalFinalUsd: paymentType == PaymentType.usd ? 0 : null,
      createdAt: DateTime.now(),
    );
    all.add(model);
    await _saveTables(all);
    
    // SINCRONIZAR CON LEDGER: Crear cargo inicial en el ledger automáticamente
    // Esto garantiza que toda tabla creada quede registrada en el ledger,
    // incluso si se usa createTable() directamente sin pasar por updateTable()
    if (_ledgerService != null) {
      final totalAmount = model.paymentType == PaymentType.cup
          ? (model.totalFinalCup ?? 0.0)
          : (model.totalFinalUsd ?? 0.0);
      final currency = model.paymentType == PaymentType.cup ? 'CUP' : 'USD';
      
      await _ledgerService!.syncTableCharge(
        tableId: model.id,
        clientId: model.clientId,
        date: model.date,
        amount: totalAmount,
        currency: currency,
        tableName: model.tableName,
      );
    }
    
    return model;
  }

  Future<void> updateTable(PaymentTableModel model) async {
    // VALIDACIONES
    if (model.clientId.isEmpty) {
      throw ArgumentError('clientId no puede estar vacío');
    }
    if (model.tableName.trim().isEmpty) {
      throw ArgumentError('tableName no puede estar vacío');
    }
    
    final all = await getAllTables();
    final idx = all.indexWhere((e) => e.id == model.id);
    if (idx >= 0) {
      all[idx] = model;
      await _saveTables(all);
      
      // SINCRONIZAR CON LEDGER: Actualizar el cargo de la tabla automáticamente
      if (_ledgerService != null) {
        final totalAmount = model.paymentType == PaymentType.cup
            ? (model.totalFinalCup ?? 0.0)
            : (model.totalFinalUsd ?? 0.0);
        final currency = model.paymentType == PaymentType.cup ? 'CUP' : 'USD';
        
        await _ledgerService!.syncTableCharge(
          tableId: model.id,
          clientId: model.clientId,
          date: model.date,
          amount: totalAmount,
          currency: currency,
          tableName: model.tableName,
        );
      }
    }
  }

  Future<void> deleteTable(String id) async {
    if (_ledgerService != null) {
      await _ledgerService!.deleteMovementsByTableId(id);
    }
    
    if (_partialPaymentService != null) {
      await _partialPaymentService!.loadPayments();
      final paymentsToDelete = _partialPaymentService!.getPaymentsByTable(id);
      
      if (paymentsToDelete.isNotEmpty) {
        for (final payment in paymentsToDelete) {
          await _partialPaymentService!.deletePayment(payment.id);
        }
      }
    }
    
    final all = await getAllTables();
    await _saveTables(all.where((e) => e.id != id).toList());
    
    final allRows = await getAllRows();
    await _saveRows(allRows.where((r) => r.tableId != id).toList());
  }

  // Rows
  Future<List<PaymentRowModel>> getAllRows() async {
    final maps = storage.getJsonList(LocalStorageService.keyRows);
    return maps.map(PaymentRowModel.fromJson).toList();
  }

  // Helpers
  Future<PaymentTableModel?> getTableById(String id) async {
    final all = await getAllTables();
    for (final t in all) {
      if (t.id == id) return t;
    }
    return null;
  }

  Future<void> replaceRowsForTable(String tableId, List<PaymentRowModel> rows) async {
    final all = await getAllRows();
    final withoutTable = all.where((r) => r.tableId != tableId).toList();
    // Ensure new rows have the correct tableId
    final normalized = rows
        .map((r) => r.tableId == tableId ? r : r.copyWith(tableId: tableId))
        .toList();
    await _saveRows([...withoutTable, ...normalized]);
  }

  Future<void> _saveRows(List<PaymentRowModel> items) async {
    await storage.setJsonList(LocalStorageService.keyRows,
        items.map((e) => e.toJson()).toList());
  }

  Future<List<PaymentRowModel>> getRowsByTable(String tableId) async {
    final all = await getAllRows();
    return all.where((r) => r.tableId == tableId).toList();
  }

  Future<PaymentRowModel> addRow({
    required String tableId,
    required String sender,
    required String receiver,
    required String country,
    required double baseAmountUsd,
    required double amountPlusPercentUsd,
    double? resultCup,
  }) async {
    final all = await getAllRows();
    final row = PaymentRowModel(
      id: IdGen.newId(),
      tableId: tableId,
      sender: sender,
      receiver: receiver,
      country: country,
      baseAmountUsd: baseAmountUsd,
      amountPlusPercentUsd: amountPlusPercentUsd,
      resultCup: resultCup,
    );
    all.add(row);
    await _saveRows(all);
    return row;
  }

  Future<void> updateRow(PaymentRowModel row) async {
    final all = await getAllRows();
    final idx = all.indexWhere((e) => e.id == row.id);
    if (idx >= 0) {
      all[idx] = row;
      await _saveRows(all);
    }
  }

  Future<void> deleteRow(String id) async {
    final all = await getAllRows();
    await _saveRows(all.where((r) => r.id != id).toList());
  }

  /// Migración: Reemplaza "en dash" (–) por guion normal (-) en nombres de tablas
  Future<void> migrateTableNames() async {
    final all = await getAllTables();
    bool hasChanges = false;
    
    final updated = all.map((table) {
      // Reemplazar "en dash" (–) y otros tipos de guiones Unicode por guion ASCII
      final newName = table.tableName
          .replaceAll('–', '-')  // en dash
          .replaceAll('—', '-')  // em dash
          .replaceAll('−', '-'); // minus sign
      
      if (newName != table.tableName) {
        hasChanges = true;
        return table.copyWith(tableName: newName);
      }
      return table;
    }).toList();
    
    if (hasChanges) {
      await _saveTables(updated);
    }
  }
}
