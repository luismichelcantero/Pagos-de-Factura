import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import 'package:pago_de_facturas/models/payment_allocation.dart';
import 'package:pago_de_facturas/models/payment_table.dart';
import 'package:pago_de_facturas/models/client_ledger_entry.dart';
import 'package:pago_de_facturas/services/local_storage_service.dart';
import 'package:pago_de_facturas/services/payment_table_service.dart';
import 'package:pago_de_facturas/services/client_ledger_service.dart';

const _uuid = Uuid();

/// ============================================================================
/// SERVICIO DE CONCILIACIÓN AUTOMÁTICA DE PAGOS
/// ============================================================================
/// 
/// Este servicio implementa la asignación automática de pagos a tablas abiertas
/// usando una regla FIFO (First In, First Out).
/// 
/// RESPONSABILIDADES:
/// - Distribuir automáticamente pagos recibidos entre tablas abiertas
/// - Aplicar saldo del cliente a tablas pendientes
/// - Registrar todas las asignaciones para trazabilidad completa
/// - Calcular appliedAmount y remainingAmount de cada tabla
/// - Mantener separación por cliente y moneda
/// 
/// REGLA DE APLICACIÓN:
/// - FIFO: aplicar primero a la tabla abierta más antigua
/// - Solo aplicar a tablas del mismo cliente y moneda
/// - No aplicar a tablas cerradas
/// - Si sobra dinero después de cerrar todas las tablas, queda como saldo a favor
/// 
/// TIPOS DE MOVIMIENTO QUE DISPARAN CONCILIACIÓN AUTOMÁTICA:
/// - paymentReceived: pago del cliente
/// - balanceApplied: uso de saldo a favor del cliente
/// 
/// ============================================================================
class PaymentAllocationService extends ChangeNotifier {
  final LocalStorageService _storage;
  final PaymentTableService _tableService;
  final ClientLedgerService _ledgerService;
  
  static const _allocationsKey = 'payment_allocations';
  
  List<PaymentAllocation> _allocations = [];
  bool _isLoading = false;

  PaymentAllocationService(
    this._storage,
    this._tableService,
    this._ledgerService,
  );

  List<PaymentAllocation> get allocations => _allocations;
  bool get isLoading => _isLoading;

  static const String _migrationKey = 'allocation_migration_v1';

  /// Carga todas las asignaciones desde el almacenamiento
  Future<void> loadAll() async {
    _isLoading = true;
    notifyListeners();

    try {
      final allocStr = _storage.getString(_allocationsKey);
      _allocations = PaymentAllocation.listFromJsonString(allocStr);
      
      // Ordenar por fecha
      _allocations.sort((a, b) => b.appliedAt.compareTo(a.appliedAt));
    } catch (e) {
      _allocations = [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Migración inicial: genera asignaciones desde movimientos existentes del ledger
  /// Se ejecuta UNA SOLA VEZ para usuarios existentes
  /// Los usuarios nuevos no necesitan esta migración porque los pagos nuevos
  /// ya generan asignaciones automáticamente.
  Future<void> migrateExistingPayments() async {
    final migrationFlag = _storage.getString(_migrationKey);
    if (migrationFlag == 'true') {
      return;
    }

    try {
      // Obtener todos los movimientos de pago del ledger
      final allEntries = _ledgerService.entries;
      final paymentEntries = allEntries.where((e) =>
          e.type == ClientMovementType.paymentReceived ||
          e.type == ClientMovementType.balanceApplied).toList();

      // Ordenar cronológicamente (más antiguo primero)
      paymentEntries.sort((a, b) => a.date.compareTo(b.date));

      int migratedPayments = 0;
      int totalAllocations = 0;

      for (final payment in paymentEntries) {
        // Si este pago ya tiene asignaciones, saltarlo
        final existingAllocations = _allocations.where((a) =>
            a.ledgerEntryId == payment.id).toList();
        
        if (existingAllocations.isNotEmpty) {
          continue;
        }

        // Si el pago ya tiene relatedTableId (forma legacy de asignación),
        // crear asignación explícita DIRECTA
        if (payment.relatedTableId != null && payment.relatedTableId!.isNotEmpty) {
          final table = await _tableService.getTableById(payment.relatedTableId!);
          if (table != null) {
            final allocation = PaymentAllocation(
              id: _uuid.v4(),
              clientId: payment.clientId,
              currency: payment.currency,
              tableId: payment.relatedTableId!,
              ledgerEntryId: payment.id,
              sourceType: payment.type.name,
              appliedAmount: payment.amount.abs(),
              appliedAt: payment.date,
              note: 'Migrado desde datos existentes (asignación directa)',
              createdAt: DateTime.now(),
              allocationMode: 'direct', // Pago dirigido a tabla específica
            );

            _allocations.add(allocation);
            totalAllocations++;
          }
        } else {
          // Pago sin tabla específica, aplicar usando FIFO
          final amountToAllocate = payment.amount.abs();
          
          try {
            final result = await allocateAmountToOpenTables(
              clientId: payment.clientId,
              currency: payment.currency,
              amount: amountToAllocate,
              ledgerEntryId: payment.id,
              sourceType: payment.type.name,
              note: 'Migrado desde datos existentes',
            );
            
            totalAllocations += result.allocations.length;
          } catch (e) {
          }
        }
        
        migratedPayments++;
      }

      // Guardar asignaciones migradas
      await _saveAllocations();

      // Marcar migración como completada
      await _storage.setString(_migrationKey, 'true');

      notifyListeners();
    } catch (e) {
    }
  }

  /// Obtiene todas las asignaciones de un cliente
  List<PaymentAllocation> getAllocationsByClient(String clientId) =>
      _allocations.where((a) => a.clientId == clientId).toList()
        ..sort((a, b) => b.appliedAt.compareTo(a.appliedAt));

  /// Obtiene asignaciones de un cliente por moneda
  List<PaymentAllocation> getAllocationsByClientCurrency(
      String clientId, String currency) =>
      _allocations
          .where((a) => a.clientId == clientId && a.currency == currency)
          .toList()
        ..sort((a, b) => b.appliedAt.compareTo(a.appliedAt));

  /// Obtiene asignaciones aplicadas a una tabla específica
  List<PaymentAllocation> getAllocationsByTable(String tableId) =>
      _allocations.where((a) => a.tableId == tableId).toList()
        ..sort((a, b) => b.appliedAt.compareTo(a.appliedAt));

  /// Calcula el monto total aplicado a una tabla
  double getAppliedAmountToTable(String tableId) {
    final tableAllocations = getAllocationsByTable(tableId);
    return tableAllocations.fold(0.0, (sum, a) => sum + a.appliedAmount);
  }

  /// Obtiene tablas abiertas de un cliente y moneda, ordenadas por fecha (FIFO)
  Future<List<PaymentTableModel>> getOpenTablesForClientCurrency(
      String clientId, String currency) async {
    final allTables = await _tableService.getAllTables();
    
    // Filtrar por cliente y moneda
    final clientTables = allTables.where((t) {
      final tableCurrency = t.paymentType == PaymentType.cup ? 'CUP' : 'USD';
      return t.clientId == clientId && tableCurrency == currency;
    }).toList();

    // Filtrar solo tablas abiertas (con saldo pendiente)
    final openTables = <PaymentTableModel>[];
    for (final table in clientTables) {
      final totalAmount = table.paymentType == PaymentType.cup
          ? (table.totalFinalCup ?? 0.0)
          : (table.totalFinalUsd ?? 0.0);
      
      final appliedAmount = getAppliedAmountToTable(table.id);
      final remaining = totalAmount - appliedAmount;
      
      if (remaining > 0.001) {
        // Tolerancia para evitar problemas de precisión
        openTables.add(table);
      }
    }

    // Ordenar por fecha (más antigua primero = FIFO)
    openTables.sort((a, b) => a.date.compareTo(b.date));

    return openTables;
  }

  /// Previsualiza cómo se distribuirá un monto entre tablas abiertas
  /// SIN ejecutar la asignación
  Future<List<AllocationPreview>> previewAllocation({
    required String clientId,
    required String currency,
    required double amount,
  }) async {
    if (amount <= 0) return [];

    final openTables = await getOpenTablesForClientCurrency(clientId, currency);
    if (openTables.isEmpty) return [];

    final previews = <AllocationPreview>[];
    double remainingAmount = amount;

    for (final table in openTables) {
      if (remainingAmount <= 0.001) break;

      final totalAmount = table.paymentType == PaymentType.cup
          ? (table.totalFinalCup ?? 0.0)
          : (table.totalFinalUsd ?? 0.0);
      
      final currentApplied = getAppliedAmountToTable(table.id);
      final currentRemaining = totalAmount - currentApplied;

      if (currentRemaining <= 0.001) continue;

      // Calcular cuánto aplicar a esta tabla
      final amountToApply = remainingAmount < currentRemaining
          ? remainingAmount
          : currentRemaining;

      final newRemaining = currentRemaining - amountToApply;
      final willClose = newRemaining <= 0.001;

      previews.add(AllocationPreview(
        tableId: table.id,
        tableName: table.tableName,
        currentRemaining: currentRemaining,
        amountToApply: amountToApply,
        newRemaining: newRemaining,
        willClose: willClose,
      ));

      remainingAmount -= amountToApply;
    }

    return previews;
  }

  /// Asigna un monto directamente a una tabla específica
  /// Se usa cuando el usuario registra un pago manualmente a una tabla concreta
  /// NO usa lógica FIFO, es una asignación directa e intencional
  Future<AllocationResult> allocateDirectToTable({
    required String tableId,
    required String clientId,
    required String currency,
    required double amount,
    required String ledgerEntryId,
    required String sourceType,
    String? note,
    DateTime? appliedAt,
  }) async {
    // VALIDACIONES
    if (amount <= 0) {
      return const AllocationResult(
        allocations: [],
        totalAllocated: 0,
        remainingAmount: 0,
        tablesAffected: 0,
        tablesClosed: 0,
      );
    }

    // Verificar que la tabla exista
    final table = await _tableService.getTableById(tableId);
    if (table == null) {
      return AllocationResult(
        allocations: const [],
        totalAllocated: 0,
        remainingAmount: amount,
        tablesAffected: 0,
        tablesClosed: 0,
      );
    }

    // Calcular cuánto se puede aplicar a esta tabla
    final totalAmount = table.paymentType == PaymentType.cup
        ? (table.totalFinalCup ?? 0.0)
        : (table.totalFinalUsd ?? 0.0);
    
    final currentApplied = getAppliedAmountToTable(tableId);
    final currentRemaining = totalAmount - currentApplied;

    if (currentRemaining <= 0.001) {
      return AllocationResult(
        allocations: const [],
        totalAllocated: 0,
        remainingAmount: amount,
        tablesAffected: 0,
        tablesClosed: 0,
      );
    }

    // Aplicar el monto (limitado al restante de la tabla)
    final amountToApply = amount < currentRemaining ? amount : currentRemaining;
    final remainingAmount = amount - amountToApply;

    // Usar fecha del movimiento o fecha actual
    final allocationDate = appliedAt ?? DateTime.now();

    // Crear registro de asignación DIRECTA
    final allocation = PaymentAllocation(
      id: _uuid.v4(),
      clientId: clientId,
      currency: currency,
      tableId: tableId,
      ledgerEntryId: ledgerEntryId,
      sourceType: sourceType,
      appliedAmount: amountToApply,
      appliedAt: allocationDate,
      note: note,
      createdAt: DateTime.now(),
      allocationMode: 'direct', // MODO DIRECTO
    );

    _allocations.add(allocation);
    await _saveAllocations();

    final newRemaining = currentRemaining - amountToApply;
    final tablesClosed = newRemaining <= 0.001 ? 1 : 0;

    final result = AllocationResult(
      allocations: [allocation],
      totalAllocated: amountToApply,
      remainingAmount: remainingAmount,
      tablesAffected: 1,
      tablesClosed: tablesClosed,
    );

    notifyListeners();
    return result;
  }

  /// Aplica automáticamente un monto a las tablas abiertas usando FIFO
  /// 
  /// Esta función:
  /// 1. Obtiene tablas abiertas del cliente/moneda ordenadas por fecha
  /// 2. Distribuye el monto entre ellas usando FIFO
  /// 3. Crea registros PaymentAllocation para cada distribución
  /// 4. Retorna resultado con información de la operación
  /// 
  /// Si sobra dinero después de cerrar todas las tablas, ese dinero
  /// queda como saldo a favor del cliente en el ledger.
  Future<AllocationResult> allocateAmountToOpenTables({
    required String clientId,
    required String currency,
    required double amount,
    required String ledgerEntryId,
    required String sourceType,
    String? note,
  }) async {
    // VALIDACIONES
    if (amount <= 0) {
      return const AllocationResult(
        allocations: [],
        totalAllocated: 0,
        remainingAmount: 0,
        tablesAffected: 0,
        tablesClosed: 0,
      );
    }

    final openTables = await getOpenTablesForClientCurrency(clientId, currency);
    
    if (openTables.isEmpty) {
      return AllocationResult(
        allocations: const [],
        totalAllocated: 0,
        remainingAmount: amount,
        tablesAffected: 0,
        tablesClosed: 0,
      );
    }

    // Distribuir el monto usando FIFO
    final newAllocations = <PaymentAllocation>[];
    double remainingAmount = amount;
    int tablesClosed = 0;

    for (final table in openTables) {
      if (remainingAmount <= 0.001) break;

      final totalAmount = table.paymentType == PaymentType.cup
          ? (table.totalFinalCup ?? 0.0)
          : (table.totalFinalUsd ?? 0.0);
      
      final currentApplied = getAppliedAmountToTable(table.id);
      final currentRemaining = totalAmount - currentApplied;

      if (currentRemaining <= 0.001) continue;

      // Calcular cuánto aplicar a esta tabla
      final amountToApply = remainingAmount < currentRemaining
          ? remainingAmount
          : currentRemaining;

      // Crear registro de asignación FIFO
      final allocation = PaymentAllocation(
        id: _uuid.v4(),
        clientId: clientId,
        currency: currency,
        tableId: table.id,
        ledgerEntryId: ledgerEntryId,
        sourceType: sourceType,
        appliedAmount: amountToApply,
        appliedAt: DateTime.now(),
        note: note,
        createdAt: DateTime.now(),
        allocationMode: 'fifo', // MODO FIFO
      );

      newAllocations.add(allocation);
      _allocations.add(allocation);
      remainingAmount -= amountToApply;

      final newRemaining = currentRemaining - amountToApply;
      if (newRemaining <= 0.001) {
        tablesClosed++;
      }
    }

    // Guardar asignaciones
    await _saveAllocations();

    final result = AllocationResult(
      allocations: newAllocations,
      totalAllocated: amount - remainingAmount,
      remainingAmount: remainingAmount,
      tablesAffected: newAllocations.length,
      tablesClosed: tablesClosed,
    );

    notifyListeners();
    return result;
  }

  /// Elimina todas las asignaciones relacionadas con una tabla
  /// Se usa cuando se elimina una tabla completa
  Future<void> deleteAllocationsByTable(String tableId) async {
    if (tableId.isEmpty) {
      return;
    }
    
    final toDelete = _allocations.where((a) => a.tableId == tableId).toList();
    
    if (toDelete.isEmpty) {
      return;
    }

    for (final allocation in toDelete) {
      _allocations.removeWhere((a) => a.id == allocation.id);
    }
    
    await _saveAllocations();
    notifyListeners();
  }

  /// Elimina todas las asignaciones relacionadas con un movimiento del ledger
  /// Se usa cuando se elimina un pago del ledger
  Future<void> deleteAllocationsByLedgerEntry(String ledgerEntryId) async {
    if (ledgerEntryId.isEmpty) {
      return;
    }
    
    final toDelete = _allocations.where((a) => a.ledgerEntryId == ledgerEntryId).toList();
    
    if (toDelete.isEmpty) {
      return;
    }

    for (final allocation in toDelete) {
      _allocations.removeWhere((a) => a.id == allocation.id);
    }
    
    await _saveAllocations();
    notifyListeners();
  }

  Future<void> _saveAllocations() async {
    try {
      final encoded = jsonEncode(_allocations.map((a) => a.toJson()).toList());
      await _storage.setString(_allocationsKey, encoded);
    } catch (e) {
    }
  }

  /// Calcula el estado de una tabla basado en las asignaciones
  /// Retorna información completa para UI
  Future<TableAllocationInfo> getTableAllocationInfo(String tableId) async {
    final table = await _tableService.getTableById(tableId);
    if (table == null) {
      return TableAllocationInfo(
        tableId: tableId,
        totalAmount: 0,
        appliedAmount: 0,
        remainingAmount: 0,
        status: 'UNKNOWN',
        allocations: const [],
      );
    }

    final totalAmount = table.paymentType == PaymentType.cup
        ? (table.totalFinalCup ?? 0.0)
        : (table.totalFinalUsd ?? 0.0);
    
    final allocations = getAllocationsByTable(tableId);
    final appliedAmount = getAppliedAmountToTable(tableId);
    final remainingAmount = totalAmount - appliedAmount;
    final status = remainingAmount > 0.001 ? 'OPEN' : 'CLOSED';

    return TableAllocationInfo(
      tableId: tableId,
      totalAmount: totalAmount,
      appliedAmount: appliedAmount,
      remainingAmount: remainingAmount,
      status: status,
      allocations: allocations,
    );
  }
}

/// Información completa de asignaciones de una tabla
class TableAllocationInfo {
  final String tableId;
  final double totalAmount;
  final double appliedAmount;
  final double remainingAmount;
  final String status; // 'OPEN', 'CLOSED', 'UNKNOWN'
  final List<PaymentAllocation> allocations;

  const TableAllocationInfo({
    required this.tableId,
    required this.totalAmount,
    required this.appliedAmount,
    required this.remainingAmount,
    required this.status,
    required this.allocations,
  });

  bool get isOpen => status == 'OPEN';
  bool get isClosed => status == 'CLOSED';
}
