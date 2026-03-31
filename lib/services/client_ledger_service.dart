import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import 'package:pago_de_facturas/models/client_ledger_entry.dart';
import 'package:pago_de_facturas/services/local_storage_service.dart';
import 'package:pago_de_facturas/services/payment_table_service.dart';
import 'package:pago_de_facturas/services/partial_payment_service.dart';
import 'package:pago_de_facturas/services/advance_payment_service.dart';
import 'package:pago_de_facturas/models/payment_table.dart';

const _uuid = Uuid();

/// ============================================================================
/// SERVICIO CENTRAL DEL SISTEMA CONTABLE
/// ============================================================================
/// 
/// Este es el servicio principal para toda la contabilidad del cliente.
/// 
/// ✅ FUENTE ÚNICA Y OFICIAL DEL BALANCE DEL CLIENTE
/// 
/// RESPONSABILIDADES:
/// - Mantener el histórico completo de movimientos contables de cada cliente
/// - Calcular el balance actual del cliente (suma algebraica de movimientos)
/// - Sincronizar automáticamente cargos de tablas
/// - Registrar pagos recibidos, créditos dados, ajustes, etc.
/// - Migrar datos legacy al ledger (una sola vez)
/// 
/// CONVENCIÓN DE SIGNOS:
/// - Movimiento POSITIVO (+): el cliente me debe a mí (cargo, ajuste débito)
/// - Movimiento NEGATIVO (-): yo le debo al cliente (pago recibido, crédito dado)
/// - Balance > 0: cliente me debe dinero
/// - Balance < 0: yo le debo dinero al cliente
/// - Balance = 0: estamos saldados
/// 
/// IMPORTANTE:
/// - Usa SIEMPRE este servicio para calcular balance del cliente
/// - NO uses servicios legacy (PartialPaymentService, AdvancePaymentService) para balance
/// - Los servicios legacy solo existen para compatibilidad y migración
/// 
/// ============================================================================
class ClientLedgerService extends ChangeNotifier {
  final LocalStorageService _storage;
  static const _ledgerKey = 'client_ledger_entries';
  static const _migrationKey = 'ledger_migration_v1';

  List<ClientLedgerEntry> _entries = [];
  bool _isLoading = false;
  bool _migrated = false;
  
  /// Servicio de asignación automática de pagos (inyectado)
  /// Usamos dynamic para evitar dependencia circular
  dynamic _allocationService;

  ClientLedgerService(this._storage);
  
  /// Inyectar el servicio de asignaciones para conciliación automática
  void setAllocationService(dynamic allocationService) {
    _allocationService = allocationService;
  }

  List<ClientLedgerEntry> get entries => _entries;
  bool get isLoading => _isLoading;
  bool get isMigrated => _migrated;

  /// Carga todos los movimientos del ledger
  Future<void> loadAll() async {
    _isLoading = true;
    notifyListeners();

    try {
      final ledgerStr = _storage.getString(_ledgerKey);
      _entries = ClientLedgerEntry.listFromJsonString(ledgerStr);
      
      // Ordenar por fecha descendente
      _entries.sort((a, b) => b.date.compareTo(a.date));
      
      // Verificar si ya se migró
      final migrationFlag = _storage.getString(_migrationKey);
      _migrated = migrationFlag == 'true';
    } catch (e) {
      _entries = [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Obtiene todos los movimientos de un cliente ordenados por fecha
  List<ClientLedgerEntry> getMovementsByClient(String clientId) =>
      _entries.where((e) => e.clientId == clientId).toList()
        ..sort((a, b) => b.date.compareTo(a.date));

  /// Obtiene movimientos de un cliente por moneda
  List<ClientLedgerEntry> getClientMovementsByCurrency(String clientId, String currency) =>
      _entries
          .where((e) => e.clientId == clientId && e.currency == currency)
          .toList()
        ..sort((a, b) => b.date.compareTo(a.date));

  /// Calcula el balance actual del cliente (suma algebraica de movimientos)
  /// Balance > 0: cliente me debe
  /// Balance < 0: yo le debo al cliente
  /// Balance = 0: estamos saldados
  double getClientBalance(String clientId, {String? currency}) {
    final movements = currency != null
        ? getClientMovementsByCurrency(clientId, currency)
        : getMovementsByClient(clientId);
    return movements.fold(0.0, (sum, e) => sum + e.amount);
  }

  /// Calcula totales por tipo de movimiento
  ClientLedgerTotals getClientTotals(String clientId, {String? currency}) {
    final movements = currency != null
        ? getClientMovementsByCurrency(clientId, currency)
        : getMovementsByClient(clientId);

    double charges = 0.0;
    double paymentsReceived = 0.0;
    double creditsGiven = 0.0;
    double adjustments = 0.0;

    for (final entry in movements) {
      switch (entry.type) {
        case ClientMovementType.charge:
          charges += entry.amount;
          break;
        case ClientMovementType.paymentReceived:
          paymentsReceived += entry.amount.abs();
          break;
        case ClientMovementType.creditGiven:
          creditsGiven += entry.amount.abs();
          break;
        case ClientMovementType.debitAdjustment:
        case ClientMovementType.creditAdjustment:
          adjustments += entry.amount;
          break;
        default:
          break;
      }
    }

    return ClientLedgerTotals(
      charges: charges,
      paymentsReceived: paymentsReceived,
      creditsGiven: creditsGiven,
      adjustments: adjustments,
      balance: getClientBalance(clientId, currency: currency),
    );
  }

  /// Calcula balance por moneda
  Map<String, double> getClientBalanceByCurrency(String clientId) {
    final usdBalance = getClientBalance(clientId, currency: 'USD');
    final cupBalance = getClientBalance(clientId, currency: 'CUP');
    return {'USD': usdBalance, 'CUP': cupBalance};
  }

  /// Agrega un nuevo movimiento
  /// 
  /// Si autoAllocate es true y el movimiento es de tipo paymentReceived o balanceApplied,
  /// se ejecuta automáticamente la conciliación contra tablas abiertas.
  Future<ClientLedgerEntry> addMovement({
    required String clientId,
    required DateTime date,
    required double amount,
    required String currency,
    required ClientMovementType type,
    required String description,
    String? relatedTableId,
    String? legacySource,
    String? legacyId,
    bool autoAllocate = true,
  }) async {
    // VALIDACIONES
    if (clientId.isEmpty) {
      throw ArgumentError('clientId no puede estar vacío');
    }
    if (currency.isEmpty || (currency != 'USD' && currency != 'CUP')) {
      throw ArgumentError('currency debe ser USD o CUP');
    }
    if (description.isEmpty) {
      throw ArgumentError('description no puede estar vacía');
    }

    final entry = ClientLedgerEntry(
      id: _uuid.v4(),
      clientId: clientId,
      date: date,
      amount: amount,
      currency: currency,
      type: type,
      description: description,
      relatedTableId: relatedTableId,
      legacySource: legacySource,
      legacyId: legacyId,
      createdAt: DateTime.now(),
    );

    _entries.add(entry);
    _entries.sort((a, b) => b.date.compareTo(a.date));
    await _saveEntries();
    notifyListeners();
    
    // CONCILIACIÓN AUTOMÁTICA
    // Si el movimiento reduce deuda del cliente o aplica saldo, asignarlo automáticamente
    if (autoAllocate && _allocationService != null) {
      final shouldAutoAllocate = type == ClientMovementType.paymentReceived ||
                                 type == ClientMovementType.balanceApplied;
      
      if (shouldAutoAllocate) {
        // CASO ESPECIAL: balanceApplied con tabla específica
        // Estos movimientos tienen amount POSITIVO pero deben generar asignación directa
        if (type == ClientMovementType.balanceApplied && 
            relatedTableId != null && 
            relatedTableId.isNotEmpty) {
          final amountToAllocate = amount.abs();
          
          try {
            await _allocationService!.allocateDirectToTable(
              tableId: relatedTableId,
              clientId: clientId,
              currency: currency,
              amount: amountToAllocate,
              ledgerEntryId: entry.id,
              sourceType: type.name,
              note: 'Saldo aplicado a tabla específica',
              appliedAt: date, // Usar fecha del movimiento
            );
          } catch (e) {
          }
        }
        // CASO NORMAL: paymentReceived con amount negativo
        else if (amount < 0) {
          // amount es negativo para pagos, convertir a positivo para la asignación
          final amountToAllocate = amount.abs();
          
          try {
            // CASO 1: Movimiento dirigido a tabla específica -> ASIGNACIÓN DIRECTA
            if (relatedTableId != null && relatedTableId.isNotEmpty) {
              await _allocationService!.allocateDirectToTable(
                tableId: relatedTableId,
                clientId: clientId,
                currency: currency,
                amount: amountToAllocate,
                ledgerEntryId: entry.id,
                sourceType: type.name,
                note: 'Pago dirigido a tabla específica',
                appliedAt: date, // Usar fecha del movimiento
              );
            } 
            // CASO 2: Movimiento general sin tabla -> ASIGNACIÓN FIFO
            else {
              await _allocationService!.allocateAmountToOpenTables(
                clientId: clientId,
                currency: currency,
                amount: amountToAllocate,
                ledgerEntryId: entry.id,
                sourceType: type.name,
                note: 'Asignación automática FIFO',
              );
            }
          } catch (e) {
          }
        }
      }
    }
    
    return entry;
  }

  /// Actualiza un movimiento existente
  Future<void> updateMovement(ClientLedgerEntry entry) async {
    final idx = _entries.indexWhere((e) => e.id == entry.id);
    if (idx >= 0) {
      _entries[idx] = entry;
      _entries.sort((a, b) => b.date.compareTo(a.date));
      await _saveEntries();
      notifyListeners();
    }
  }

  /// Elimina un movimiento
  /// También elimina las asignaciones relacionadas si existen
  Future<void> deleteMovement(String id) async {
    // Eliminar asignaciones relacionadas primero
    if (_allocationService != null) {
      try {
        await _allocationService!.deleteAllocationsByLedgerEntry(id);
      } catch (e) {
      }
    }
    
    _entries.removeWhere((e) => e.id == id);
    await _saveEntries();
    notifyListeners();
  }

  /// Sincroniza el cargo de una tabla en el ledger
  /// Si existe, lo actualiza. Si no existe, lo crea.
  /// ESTA ES LA FUNCIÓN CENTRAL PARA MANTENER TABLAS SINCRONIZADAS CON EL LEDGER
  Future<void> syncTableCharge({
    required String tableId,
    required String clientId,
    required DateTime date,
    required double amount,
    required String currency,
    required String tableName,
  }) async {
    // VALIDACIONES
    if (tableId.isEmpty) {
      throw ArgumentError('tableId no puede estar vacío');
    }
    if (clientId.isEmpty) {
      throw ArgumentError('clientId no puede estar vacío');
    }
    if (tableName.trim().isEmpty) {
      throw ArgumentError('tableName no puede estar vacío');
    }
    if (currency != 'USD' && currency != 'CUP') {
      throw ArgumentError('currency debe ser USD o CUP');
    }
    
    // Buscar si ya existe un cargo para esta tabla
    final existingCharge = _entries.firstWhere(
      (e) => e.relatedTableId == tableId && e.type == ClientMovementType.charge,
      orElse: () => ClientLedgerEntry(
        id: '',
        clientId: '',
        date: DateTime.now(),
        amount: 0,
        currency: '',
        type: ClientMovementType.charge,
        description: '',
        createdAt: DateTime.now(),
      ),
    );

    if (existingCharge.id.isNotEmpty) {
      // ACTUALIZAR cargo existente
      final updated = existingCharge.copyWith(
        date: date,
        amount: amount,
        currency: currency,
        description: 'Cargo por tabla: $tableName',
      );
      await updateMovement(updated);
    } else {
      // CREAR nuevo cargo
      await addMovement(
        clientId: clientId,
        date: date,
        amount: amount,
        currency: currency,
        type: ClientMovementType.charge,
        description: 'Cargo por tabla: $tableName',
        relatedTableId: tableId,
      );
    }
  }

  /// Elimina todos los movimientos relacionados con una tabla
  /// Se usa cuando se elimina una tabla completa
  /// También elimina las asignaciones relacionadas
  Future<void> deleteMovementsByTableId(String tableId) async {
    // VALIDACIÓN
    if (tableId.isEmpty) {
      return;
    }
    
    // Eliminar asignaciones de esta tabla primero
    if (_allocationService != null) {
      try {
        await _allocationService!.deleteAllocationsByTable(tableId);
      } catch (e) {
      }
    }
    
    final toDelete = _entries.where((e) => e.relatedTableId == tableId).toList();
    
    if (toDelete.isEmpty) {
      return;
    }

    for (final entry in toDelete) {
      _entries.removeWhere((e) => e.id == entry.id);
    }
    
    await _saveEntries();
    notifyListeners();
  }

  /// Busca y elimina un movimiento de pago recibido basado en legacyId (preferido) o criterios legacy
  /// Se usa cuando se elimina un abono parcial
  Future<void> deletePaymentMovement({
    required String clientId,
    required String tableId,
    required double amount,
    required DateTime date,
    String? partialPaymentId,
  }) async {
    // VALIDACIONES
    if (clientId.isEmpty) {
      return;
    }
    if (tableId.isEmpty) {
      return;
    }
    
    ClientLedgerEntry? matchingMovement;
    
    // MÉTODO 1 (PREFERIDO): Buscar por legacyId si está disponible
    if (partialPaymentId != null && partialPaymentId.isNotEmpty) {
      matchingMovement = _entries.firstWhere(
        (e) =>
            e.legacySource == 'partial_payment' &&
            e.legacyId == partialPaymentId,
        orElse: () => ClientLedgerEntry(
          id: '',
          clientId: '',
          date: DateTime.now(),
          amount: 0,
          currency: '',
          type: ClientMovementType.charge,
          description: '',
          createdAt: DateTime.now(),
        ),
      );
      
      if (matchingMovement.id.isNotEmpty) {
        await deleteMovement(matchingMovement.id);
        return;
      }
    }
    
    // MÉTODO 2 (FALLBACK): Buscar por criterios legacy (para datos antiguos)
    final tolerance = 0.01; // tolerancia para comparación de doubles
    matchingMovement = _entries.firstWhere(
      (e) =>
          e.clientId == clientId &&
          e.relatedTableId == tableId &&
          e.type == ClientMovementType.paymentReceived &&
          (e.amount + amount).abs() < tolerance && // amount es negativo en ledger
          e.date.difference(date).inDays.abs() < 1, // mismo día
      orElse: () => ClientLedgerEntry(
        id: '',
        clientId: '',
        date: DateTime.now(),
        amount: 0,
        currency: '',
        type: ClientMovementType.charge,
        description: '',
        createdAt: DateTime.now(),
      ),
    );

    if (matchingMovement.id.isNotEmpty) {
      await deleteMovement(matchingMovement.id);
    }
  }

  Future<void> _saveEntries() async {
    try {
      final encoded = jsonEncode(_entries.map((e) => e.toJson()).toList());
      await _storage.setString(_ledgerKey, encoded);
    } catch (e) {
    }
  }

  /// MIGRACIÓN AUTOMÁTICA DE DATOS ANTIGUOS
  /// Convierte tablas, abonos y adelantos antiguos en movimientos del ledger
  /// Esta migración se ejecuta UNA SOLA VEZ y es compatible con datos existentes
  /// Usa campos legacy estructurados para evitar duplicados de forma robusta
  Future<void> migrateOldData({
    required PaymentTableService tableService,
    required PartialPaymentService partialPaymentService,
    required AdvancePaymentService advancePaymentService,
  }) async {
    // Si ya se migró, no hacer nada
    if (_migrated) {
      return;
    }
    
    try {
      final allTables = await tableService.getAllTables();
      final allPartialPayments = partialPaymentService.getAllPayments();
      final allAdvancePayments = advancePaymentService.advancePayments;
      final allSaldoUsages = advancePaymentService.saldoUsages;

      int migratedTables = 0;
      int migratedPayments = 0;
      int migratedAdvances = 0;
      int migratedUsages = 0;

      // Migrar tablas como CARGOS
      for (final table in allTables) {
        // Verificar si ya existe movimiento para esta tabla usando relatedTableId
        final exists = _entries.any((e) => 
          e.relatedTableId == table.id && 
          e.type == ClientMovementType.charge
        );
        
        if (!exists) {
          final totalAmount = table.paymentType == PaymentType.cup
              ? table.totalFinalCup ?? 0.0
              : table.totalFinalUsd ?? 0.0;
          final currency = table.paymentType == PaymentType.cup ? 'CUP' : 'USD';

          // IMPORTANTE: NO ejecutar conciliación automática durante migración
          await addMovement(
            clientId: table.clientId,
            date: table.date,
            amount: totalAmount, // Positivo = cliente me debe
            currency: currency,
            type: ClientMovementType.charge,
            description: 'Cargo por tabla: ${table.tableName}',
            relatedTableId: table.id,
            legacySource: null, // Tablas no son legacy, son la fuente principal
            legacyId: null,
            autoAllocate: false, // NO ejecutar conciliación en migración
          );
          migratedTables++;
        }
      }

      // Migrar abonos parciales como PAGOS RECIBIDOS
      for (final payment in allPartialPayments) {
        // Verificar si ya existe usando legacyId (robusto) o fallback a descripción
        final existsByLegacy = _entries.any((e) => 
          e.legacySource == 'partial_payment' && e.legacyId == payment.id
        );
        final existsByDescription = _entries.any((e) => 
          e.description.contains('Abono migrado ID: ${payment.id}')
        );
        
        if (!existsByLegacy && !existsByDescription) {
          final currency = payment.currency == PaymentType.cup ? 'CUP' : 'USD';
          
          // IMPORTANTE: NO ejecutar conciliación automática durante migración
          await addMovement(
            clientId: payment.clientId,
            date: payment.date,
            amount: -payment.amount, // Negativo = pago recibido
            currency: currency,
            type: ClientMovementType.paymentReceived,
            description: 'Pago recibido (migrado de abono legacy)',
            relatedTableId: payment.paymentTableId.isNotEmpty ? payment.paymentTableId : null,
            legacySource: 'partial_payment',
            legacyId: payment.id,
            autoAllocate: false, // NO ejecutar conciliación en migración
          );
          migratedPayments++;
        }
      }

      // Migrar adelantos como CRÉDITOS DADOS
      for (final advance in allAdvancePayments) {
        final existsByLegacy = _entries.any((e) => 
          e.legacySource == 'advance_payment' && e.legacyId == advance.id
        );
        final existsByDescription = _entries.any((e) => 
          e.description.contains('Adelanto migrado ID: ${advance.id}')
        );
        
        if (!existsByLegacy && !existsByDescription) {
          // IMPORTANTE: NO ejecutar conciliación automática durante migración
          await addMovement(
            clientId: advance.clientId,
            date: advance.date,
            amount: -advance.amount, // Negativo = yo le debo al cliente
            currency: advance.currency,
            type: ClientMovementType.creditGiven,
            description: 'Saldo a favor del cliente (migrado de adelanto legacy)',
            legacySource: 'advance_payment',
            legacyId: advance.id,
            autoAllocate: false, // NO ejecutar conciliación en migración
          );
          migratedAdvances++;
        }
      }

      // Migrar usos de saldo como APLICACIÓN DE BALANCE
      for (final usage in allSaldoUsages) {
        final existsByLegacy = _entries.any((e) => 
          e.legacySource == 'saldo_usage' && e.legacyId == usage.id
        );
        final existsByDescription = _entries.any((e) => 
          e.description.contains('Uso de saldo migrado ID: ${usage.id}')
        );
        
        if (!existsByLegacy && !existsByDescription) {
          // IMPORTANTE: NO ejecutar conciliación automática durante migración
          await addMovement(
            clientId: usage.clientId,
            date: usage.date,
            amount: usage.amountUsed, // Positivo = usó saldo para pagar deuda
            currency: usage.currency,
            type: ClientMovementType.balanceApplied,
            description: 'Aplicación de saldo a favor (migrado de uso legacy)',
            relatedTableId: usage.paymentTableId,
            legacySource: 'saldo_usage',
            legacyId: usage.id,
            autoAllocate: false, // NO ejecutar conciliación en migración
          );
          migratedUsages++;
        }
      }

      // Marcar como migrado
      await _storage.setString(_migrationKey, 'true');
      _migrated = true;
      
      notifyListeners();
    } catch (e) {
    }
  }

  /// Obtiene el total de cargos de un cliente
  double getChargesTotal(String clientId, {String? currency}) {
    final movements = currency != null
        ? getClientMovementsByCurrency(clientId, currency)
        : getMovementsByClient(clientId);
    return movements
        .where((e) => e.type == ClientMovementType.charge)
        .fold(0.0, (sum, e) => sum + e.amount);
  }

  /// Obtiene el total de pagos recibidos de un cliente
  double getPaymentsTotal(String clientId, {String? currency}) {
    final movements = currency != null
        ? getClientMovementsByCurrency(clientId, currency)
        : getMovementsByClient(clientId);
    return movements
        .where((e) => e.type == ClientMovementType.paymentReceived)
        .fold(0.0, (sum, e) => sum + e.amount.abs());
  }

  /// Obtiene el total de créditos dados a un cliente
  double getCreditsTotal(String clientId, {String? currency}) {
    final movements = currency != null
        ? getClientMovementsByCurrency(clientId, currency)
        : getMovementsByClient(clientId);
    return movements
        .where((e) => e.type == ClientMovementType.creditGiven)
        .fold(0.0, (sum, e) => sum + e.amount.abs());
  }

  /// ============================================================================
  /// ESTADO DE CUENTA POR MONEDA
  /// ============================================================================
  
  /// Calcula el estado de la cuenta del cliente para una moneda específica
  /// OPEN: cuando el balance != 0
  /// CLOSED: cuando el balance == 0
  /// 
  /// IMPORTANTE: El estado NO se cierra cuando el saldo cruza por cero,
  /// solo cuando el saldo queda exactamente en 0.
  /// Usa tolerancia para evitar problemas de floating point.
  String getAccountStatus(String clientId, String currency) {
    final balance = getClientBalance(clientId, currency: currency);
    const tolerance = 0.0001;
    return balance.abs() < tolerance ? 'CLOSED' : 'OPEN';
  }

  /// Verifica si la cuenta está abierta para una moneda
  bool isAccountOpen(String clientId, String currency) =>
      getAccountStatus(clientId, currency) == 'OPEN';

  /// Verifica si la cuenta está cerrada para una moneda
  bool isAccountClosed(String clientId, String currency) =>
      getAccountStatus(clientId, currency) == 'CLOSED';

  /// Obtiene el estado de todas las monedas del cliente
  /// Retorna un mapa {'USD': 'OPEN/CLOSED', 'CUP': 'OPEN/CLOSED'}
  Map<String, String> getAllAccountStatuses(String clientId) {
    return {
      'USD': getAccountStatus(clientId, 'USD'),
      'CUP': getAccountStatus(clientId, 'CUP'),
    };
  }

  /// ============================================================================
  /// CÁLCULO DE APLICACIÓN DE PAGOS A TABLAS
  /// ============================================================================

  /// Calcula cuánto dinero se ha aplicado a una tabla específica
  /// IMPORTANTE: Usa el servicio de asignaciones si está disponible para cálculo preciso.
  /// Fallback: suma movimientos del ledger relacionados con la tabla (método legacy)
  double getAppliedAmountToTable(String tableId) {
    // MÉTODO PREFERIDO: Usar asignaciones explícitas
    if (_allocationService != null) {
      try {
        return _allocationService!.getAppliedAmountToTable(tableId);
      } catch (e) {
      }
    }
    
    // MÉTODO FALLBACK (LEGACY): Sumar pagos relacionados con la tabla
    final payments = _entries.where((e) =>
        e.relatedTableId == tableId &&
        (e.type == ClientMovementType.paymentReceived || 
         e.type == ClientMovementType.balanceApplied)).toList();
    
    // Los pagos son negativos en el ledger, retornamos valor absoluto
    return payments.fold(0.0, (sum, e) => sum + e.amount.abs());
  }

  /// Calcula el monto restante de una tabla
  /// remainingAmount = totalAmount - appliedAmount
  /// Si remainingAmount > 0: tabla OPEN
  /// Si remainingAmount <= 0: tabla CLOSED
  double getRemainingAmountForTable(String tableId, double totalAmount) {
    final appliedAmount = getAppliedAmountToTable(tableId);
    return totalAmount - appliedAmount;
  }

  /// Obtiene el estado de una tabla
  /// 'OPEN': remainingAmount > 0
  /// 'CLOSED': remainingAmount <= 0
  String getTableStatus(String tableId, double totalAmount) {
    final remaining = getRemainingAmountForTable(tableId, totalAmount);
    return remaining > 0 ? 'OPEN' : 'CLOSED';
  }

  /// Verifica si una tabla está abierta
  bool isTableOpen(String tableId, double totalAmount) =>
      getTableStatus(tableId, totalAmount) == 'OPEN';

  /// Verifica si una tabla está cerrada
  bool isTableClosed(String tableId, double totalAmount) =>
      getTableStatus(tableId, totalAmount) == 'CLOSED';

  /// Obtiene información completa de una tabla (para UI)
  TableAccountInfo getTableAccountInfo(String tableId, double totalAmount) {
    final appliedAmount = getAppliedAmountToTable(tableId);
    final remainingAmount = totalAmount - appliedAmount;
    final status = remainingAmount > 0 ? 'OPEN' : 'CLOSED';
    
    return TableAccountInfo(
      tableId: tableId,
      totalAmount: totalAmount,
      appliedAmount: appliedAmount,
      remainingAmount: remainingAmount,
      status: status,
    );
  }
}

/// Totales de movimientos por cliente
class ClientLedgerTotals {
  final double charges;
  final double paymentsReceived;
  final double creditsGiven;
  final double adjustments;
  final double balance;

  const ClientLedgerTotals({
    required this.charges,
    required this.paymentsReceived,
    required this.creditsGiven,
    required this.adjustments,
    required this.balance,
  });
}

/// Información contable de una tabla
class TableAccountInfo {
  final String tableId;
  final double totalAmount;
  final double appliedAmount;
  final double remainingAmount;
  final String status; // 'OPEN' o 'CLOSED'

  const TableAccountInfo({
    required this.tableId,
    required this.totalAmount,
    required this.appliedAmount,
    required this.remainingAmount,
    required this.status,
  });

  bool get isOpen => status == 'OPEN';
  bool get isClosed => status == 'CLOSED';
}
