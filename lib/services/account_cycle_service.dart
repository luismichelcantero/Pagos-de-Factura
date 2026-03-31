import 'package:flutter/foundation.dart';
import 'package:pago_de_facturas/models/account_cycle.dart';
import 'package:pago_de_facturas/models/account_cycle_snapshot.dart';
import 'package:pago_de_facturas/models/client_ledger_entry.dart';
import 'package:pago_de_facturas/models/payment_table.dart';
import 'package:pago_de_facturas/services/client_ledger_service.dart';
import 'package:pago_de_facturas/services/payment_table_service.dart';
import 'package:pago_de_facturas/services/local_storage_service.dart';
import 'package:uuid/uuid.dart';

const _uuid = Uuid();

/// Servicio para reconstruir y gestionar ciclos de estados de cuenta
/// 
/// Este servicio reconstruye ciclos dinámicamente desde el ledger.
/// Un ciclo se abre cuando el balance pasa de 0 a != 0
/// y se cierra cuando vuelve a 0.
class AccountCycleService extends ChangeNotifier {
  final ClientLedgerService _ledgerService;
  final PaymentTableService _tableService;
  final LocalStorageService _storageService;
  
  static const double _tolerance = 0.0001; // Tolerancia para comparación de cero
  static const String _snapshotsKey = 'account_cycle_snapshots';
  static const String _manualClosuresKey = 'manual_cycle_closures';
  
  /// Cache de snapshots en memoria
  List<AccountCycleSnapshot> _snapshots = [];
  bool _snapshotsLoaded = false;
  
  /// Cache de cierres manuales
  List<ManualCycleClosure> _manualClosures = [];
  bool _manualClosuresLoaded = false;

  AccountCycleService(this._ledgerService, this._tableService, this._storageService);

  /// Reconstruye todos los ciclos de un cliente para una moneda específica
  /// Retorna lista ordenada: primero OPEN, luego CLOSED (más reciente primero)
  /// 
  /// NOTA: Implementa reconstrucción secuencial de cierres manuales múltiples.
  /// Cada cierre manual se aplica exactamente una vez en orden cronológico.
  Future<List<AccountCycle>> getCyclesForClient(String clientId, String clientName, String currency) async {
    await _loadSnapshotsIfNeeded();
    await _loadManualClosuresIfNeeded();
    
    final movements = _ledgerService.getClientMovementsByCurrency(clientId, currency);
    
    if (movements.isEmpty) {
      // Sin movimientos, solo retornar snapshots cerrados si existen
      final closedFromSnapshots = _snapshots
          .where((s) => s.clientId == clientId && s.currency == currency)
          .map((s) => s.toCycle())
          .toList();
      return closedFromSnapshots;
    }

    // Ordenar cronológicamente (más antiguo primero)
    movements.sort((a, b) => a.date.compareTo(b.date));
    
    // Obtener cierres manuales de este cliente/moneda ordenados cronológicamente
    final manualClosures = _manualClosures
        .where((c) => c.clientId == clientId && c.currency == currency)
        .toList()
      ..sort((a, b) => a.closedAt.compareTo(b.closedAt));

    final cycles = <AccountCycle>[];
    
    // Reconstruir secuencialmente usando cierres manuales
    final processedCycles = await _reconstructSequentially(
      clientId: clientId,
      clientName: clientName,
      currency: currency,
      movements: movements,
      manualClosures: manualClosures,
    );
    
    cycles.addAll(processedCycles);

    // Cargar ciclos cerrados desde snapshots (los que no fueron reconstruidos arriba)
    final closedFromSnapshots = _snapshots
        .where((s) => s.clientId == clientId && s.currency == currency)
        .where((s) {
          // Solo agregar si no existe ya en cycles (comparar por datos, no por id)
          return !cycles.any((c) => 
            c.clientId == s.clientId &&
            c.currency == s.currency &&
            c.openedAt == s.openedAt &&
            c.closedAt == s.closedAt
          );
        })
        .map((s) => s.toCycle())
        .toList();
    
    cycles.addAll(closedFromSnapshots);

    // Ordenar: OPEN primero, luego CLOSED por fecha más reciente
    cycles.sort((a, b) {
      if (a.isOpen && !b.isOpen) return -1;
      if (!a.isOpen && b.isOpen) return 1;
      return b.openedAt.compareTo(a.openedAt);
    });

    return cycles;
  }

  /// Obtiene todos los ciclos de todos los clientes
  /// Retorna mapa {clientId: {currency: [cycles]}}
  Future<Map<String, Map<String, List<AccountCycle>>>> getAllCycles() async {
    final allMovements = _ledgerService.entries;
    final clientCurrencyPairs = <String, Set<String>>{};

    // Identificar todos los pares (clientId, currency) únicos
    for (final entry in allMovements) {
      if (!clientCurrencyPairs.containsKey(entry.clientId)) {
        clientCurrencyPairs[entry.clientId] = {};
      }
      clientCurrencyPairs[entry.clientId]!.add(entry.currency);
    }

    final result = <String, Map<String, List<AccountCycle>>>{};

    // Reconstruir ciclos para cada cliente+moneda
    for (final clientId in clientCurrencyPairs.keys) {
      result[clientId] = {};
      for (final currency in clientCurrencyPairs[clientId]!) {
        // Nota: clientName se podría obtener de ClientService si fuera necesario
        final cycles = await getCyclesForClient(clientId, '', currency);
        result[clientId]![currency] = cycles;
      }
    }

    return result;
  }

  /// Construye un ciclo a partir de movimientos
  Future<AccountCycle> _buildCycle({
    required String clientId,
    required String clientName,
    required String currency,
    required List<ClientLedgerEntry> movements,
    required DateTime openedAt,
    required DateTime? closedAt,
    required double netBalance,
    required String status,
    required String? closureType,
  }) async {
    // Calcular totales
    double totalCharges = 0.0;
    double totalPayments = 0.0;
    double totalBalanceApplied = 0.0;
    double totalAdjustments = 0.0;

    final tableIds = <String>{};
    final ledgerEntryIds = <String>[];
    
    // Calcular última fecha de actividad
    DateTime? lastActivity;
    for (final entry in movements) {
      if (lastActivity == null || entry.date.isAfter(lastActivity)) {
        lastActivity = entry.date;
      }
    }

    for (final entry in movements) {
      ledgerEntryIds.add(entry.id);
      
      // Solo agregar tableIds de cargos (charges)
      // Los abonos no deben contribuir a la lista de tablas del ciclo
      if (entry.type == ClientMovementType.charge && 
          entry.relatedTableId != null && 
          entry.relatedTableId!.isNotEmpty) {
        tableIds.add(entry.relatedTableId!);
      }

      switch (entry.type) {
        case ClientMovementType.charge:
          totalCharges += entry.amount;
          break;
        case ClientMovementType.paymentReceived:
          totalPayments += entry.amount.abs();
          break;
        case ClientMovementType.balanceApplied:
          totalBalanceApplied += entry.amount.abs();
          break;
        case ClientMovementType.creditGiven:
        case ClientMovementType.debitAdjustment:
        case ClientMovementType.creditAdjustment:
        case ClientMovementType.refund:
          totalAdjustments += entry.amount;
          break;
        default:
          break;
      }
    }

    // Construir resumen de tablas
    final tablesSummary = await _buildTablesSummary(tableIds.toList());

    return AccountCycle(
      id: _uuid.v4(),
      clientId: clientId,
      clientName: clientName,
      currency: currency,
      status: status,
      closureType: closureType,
      openedAt: openedAt,
      closedAt: closedAt,
      lastActivityDate: lastActivity,
      totalCharges: totalCharges,
      totalPayments: totalPayments,
      totalBalanceApplied: totalBalanceApplied,
      totalAdjustments: totalAdjustments,
      netBalance: netBalance,
      tableIds: tableIds.toList(),
      ledgerEntryIds: ledgerEntryIds,
      movements: movements,
      tablesSummary: tablesSummary,
    );
  }

  /// Construye resumen de tablas para un ciclo
  /// Si una tabla no existe, crea un TableSummary de respaldo para mantener el historial documental
  Future<List<TableSummary>> _buildTablesSummary(List<String> tableIds) async {
    final summaries = <TableSummary>[];
    
    try {
      final allTables = await _tableService.getAllTables();

      for (final tableId in tableIds) {
        try {
          final table = allTables.firstWhere(
            (t) => t.id == tableId,
            orElse: () => throw Exception('Table not found: $tableId'),
          );

          final totalAmount = table.paymentType == PaymentType.cup
              ? (table.totalFinalCup ?? 0.0)
              : (table.totalFinalUsd ?? table.totalPlusPercentUsd);

          double appliedAmount = 0.0;
          try {
            appliedAmount = _ledgerService.getAppliedAmountToTable(tableId);
          } catch (e) {
            appliedAmount = 0.0;
          }

          final remainingAmount = totalAmount - appliedAmount;
          final status = remainingAmount > 0 ? 'OPEN' : 'CLOSED';

          summaries.add(TableSummary(
            tableId: tableId,
            tableName: table.tableName,
            date: table.date,
            totalAmount: totalAmount,
            appliedAmount: appliedAmount,
            remainingAmount: remainingAmount,
            status: status,
          ));
        } catch (e) {
          // Crear resumen para tabla eliminada
          // Esto permite que el ciclo histórico siempre se pueda reconstruir
          summaries.add(TableSummary(
            tableId: tableId,
            tableName: 'Tabla eliminada',
            date: DateTime.now(),
            totalAmount: 0.0,
            appliedAmount: 0.0,
            remainingAmount: 0.0,
            status: 'ARCHIVED',
          ));
        }
      }
    } catch (e) {
      // Si falla completamente el servicio de tablas, crear respaldos para todas
      for (final tableId in tableIds) {
        summaries.add(TableSummary(
          tableId: tableId,
          tableName: 'Tabla no disponible',
          date: DateTime.now(),
          totalAmount: 0.0,
          appliedAmount: 0.0,
          remainingAmount: 0.0,
          status: 'ARCHIVED',
        ));
      }
    }

    // Ordenar por fecha (más reciente primero)
    summaries.sort((a, b) => b.date.compareTo(a.date));

    return summaries;
  }

  /// Verifica si un valor es prácticamente cero (con tolerancia)
  bool _isZero(double value) => value.abs() < _tolerance;
  
  /// Carga snapshots desde almacenamiento local si aún no están cargados
  Future<void> _loadSnapshotsIfNeeded() async {
    if (_snapshotsLoaded) return;
    
    try {
      final jsonList = _storageService.getJsonList(_snapshotsKey);
      _snapshots = jsonList.map((json) {
        try {
          return AccountCycleSnapshot.fromJson(json);
        } catch (e) {
          return null;
        }
      }).whereType<AccountCycleSnapshot>().toList();
      
      _snapshotsLoaded = true;
    } catch (e) {
      _snapshots = [];
      _snapshotsLoaded = true;
    }
  }
  
  /// Guarda snapshot de un ciclo cerrado si no existe ya
  Future<void> _saveSnapshotIfNeeded(AccountCycle cycle) async {
    if (cycle.isOpen) return;
    
    try {
      await _loadSnapshotsIfNeeded();
      
      // Verificar si ya existe snapshot para este ciclo
      final exists = _snapshots.any((s) => 
        s.clientId == cycle.clientId && 
        s.currency == cycle.currency &&
        s.openedAt == cycle.openedAt &&
        s.closedAt == cycle.closedAt
      );
      
      if (exists) {
        return;
      }
      
      // Crear y guardar snapshot
      final snapshot = AccountCycleSnapshot.fromCycle(cycle);
      _snapshots.add(snapshot);
      
      await _persistSnapshots();
    } catch (e) {
    }
  }
  
  /// Persiste todos los snapshots en almacenamiento local
  Future<void> _persistSnapshots() async {
    try {
      final jsonList = _snapshots.map((s) => s.toJson()).toList();
      await _storageService.setJsonList(_snapshotsKey, jsonList);
      notifyListeners();
    } catch (e) {
    }
  }
  
  /// Obtiene todos los snapshots guardados
  Future<List<AccountCycleSnapshot>> getAllSnapshots() async {
    await _loadSnapshotsIfNeeded();
    return List.from(_snapshots);
  }
  
  /// Obtiene snapshots de un cliente específico
  Future<List<AccountCycleSnapshot>> getClientSnapshots(String clientId, String currency) async {
    await _loadSnapshotsIfNeeded();
    return _snapshots
        .where((s) => s.clientId == clientId && s.currency == currency)
        .toList();
  }
  
  /// Elimina un snapshot específico
  Future<void> deleteSnapshot(String snapshotId) async {
    await _loadSnapshotsIfNeeded();
    _snapshots.removeWhere((s) => s.id == snapshotId);
    await _persistSnapshots();
  }
  
  /// Cierra manualmente un negocio/ciclo abierto
  /// 
  /// Este método es solo documental y no modifica el ledger.
  /// Guarda un snapshot del ciclo con el saldo actual y marca el cierre como manual.
  /// Además, guarda un registro persistente de cierre manual para que getCyclesForClient lo respete.
  Future<void> closeManually(AccountCycle cycle) async {
    if (cycle.isClosed) {
      throw Exception('El ciclo ya está cerrado');
    }
    
    final closureDate = DateTime.now();
    
    // Crear ciclo cerrado manualmente
    final closedCycle = await _buildCycle(
      clientId: cycle.clientId,
      clientName: cycle.clientName,
      currency: cycle.currency,
      movements: cycle.movements,
      openedAt: cycle.openedAt,
      closedAt: closureDate,
      netBalance: cycle.netBalance,
      status: 'CLOSED',
      closureType: 'MANUAL',
    );
    
    // Guardar snapshot (fuerza guardado para cierre manual)
    await _loadSnapshotsIfNeeded();
    final snapshot = AccountCycleSnapshot.fromCycle(closedCycle);
    _snapshots.add(snapshot);
    await _persistSnapshots();
    
    // Guardar registro de cierre manual persistente
    await _loadManualClosuresIfNeeded();
    final manualClosure = ManualCycleClosure(
      id: _uuid.v4(),
      clientId: cycle.clientId,
      currency: cycle.currency,
      openedAt: cycle.openedAt,
      closedAt: closureDate,
      finalBalance: cycle.netBalance,
      ledgerEntryIds: cycle.ledgerEntryIds,
      lastActivityDate: cycle.lastActivityDate,
    );
    _manualClosures.add(manualClosure);
    await _persistManualClosures();
    
    // Notificar a listeners para refrescar UI
    notifyListeners();
  }
  
  /// Carga cierres manuales desde almacenamiento local si aún no están cargados
  Future<void> _loadManualClosuresIfNeeded() async {
    if (_manualClosuresLoaded) return;
    
    try {
      final jsonList = _storageService.getJsonList(_manualClosuresKey);
      _manualClosures = jsonList.map((json) {
        try {
          return ManualCycleClosure.fromJson(json);
        } catch (e) {
          return null;
        }
      }).whereType<ManualCycleClosure>().toList();
      
      _manualClosuresLoaded = true;
    } catch (e) {
      _manualClosures = [];
      _manualClosuresLoaded = true;
    }
  }
  
  /// Persiste todos los cierres manuales en almacenamiento local
  Future<void> _persistManualClosures() async {
    try {
      final jsonList = _manualClosures.map((c) => c.toJson()).toList();
      await _storageService.setJsonList(_manualClosuresKey, jsonList);
    } catch (e) {
      debugPrint('Error persisting manual closures: $e');
    }
  }
  
  /// Reconstruye ciclos secuencialmente respetando cierres manuales en orden cronológico
  /// 
  /// Esta función procesa movimientos en orden cronológico y aplica cierres manuales
  /// exactamente donde corresponden según su bloque de ledgerEntryIds.
  /// 
  /// CONSTRUCCIÓN EXPLÍCITA: cada cierre manual se construye directamente aquí
  /// y se agrega al resultado inmediatamente, SIN depender de snapshots.
  Future<List<AccountCycle>> _reconstructSequentially({
    required String clientId,
    required String clientName,
    required String currency,
    required List<ClientLedgerEntry> movements,
    required List<ManualCycleClosure> manualClosures,
  }) async {
    final cycles = <AccountCycle>[];
    
    if (movements.isEmpty) return cycles;
    
    // Movimientos restantes por procesar (inicialmente todos)
    var remainingMovements = List<ClientLedgerEntry>.from(movements);
    
    // Procesar cada cierre manual en orden cronológico
    for (final closure in manualClosures) {
      if (remainingMovements.isEmpty) break;
      
      // Identificar el bloque exacto de movimientos de este cierre manual
      final closureEntryIds = closure.ledgerEntryIds.toSet();
      final closureMovements = <ClientLedgerEntry>[];
      final afterClosureMovements = <ClientLedgerEntry>[];
      
      bool foundAllClosureEntries = false;
      
      for (final m in remainingMovements) {
        if (closureEntryIds.contains(m.id)) {
          closureMovements.add(m);
          
          // Si ya encontramos todos los IDs del cierre, marcar como completo
          if (closureMovements.length == closureEntryIds.length) {
            foundAllClosureEntries = true;
          }
        } else if (foundAllClosureEntries) {
          // Movimientos posteriores al cierre
          afterClosureMovements.add(m);
        }
      }
      
      // Solo procesar si encontramos el bloque completo del cierre manual
      if (closureMovements.length == closureEntryIds.length && closureMovements.isNotEmpty) {
        // Ordenar movimientos cronológicamente
        closureMovements.sort((a, b) => a.date.compareTo(b.date));
        
        // CONSTRUCCIÓN EXPLÍCITA: Construir el ciclo cerrado manual inmediatamente
        final manualCycle = await _buildCycle(
          clientId: clientId,
          clientName: clientName,
          currency: currency,
          movements: closureMovements,
          openedAt: closure.openedAt,
          closedAt: closure.closedAt,
          netBalance: closure.finalBalance,
          status: 'CLOSED',
          closureType: 'MANUAL',
        );
        
        // Agregar directamente al resultado
        cycles.add(manualCycle);
        
        // Guardar snapshot si no existe ya (como respaldo histórico)
        await _saveSnapshotIfNeeded(manualCycle);
        
        // Actualizar movimientos restantes
        remainingMovements = afterClosureMovements;
      }
    }
    
    // Procesar movimientos restantes (los que no fueron cerrados manualmente)
    if (remainingMovements.isNotEmpty) {
      await _processRemainingMovements(
        clientId: clientId,
        clientName: clientName,
        currency: currency,
        movements: remainingMovements,
        cycles: cycles,
      );
    }
    
    return cycles;
  }
  
  /// Procesa movimientos restantes después de aplicar todos los cierres manuales
  /// 
  /// Detecta cierres automáticos (balance == 0) o deja ciclos OPEN (balance != 0)
  Future<void> _processRemainingMovements({
    required String clientId,
    required String clientName,
    required String currency,
    required List<ClientLedgerEntry> movements,
    required List<AccountCycle> cycles,
  }) async {
    if (movements.isEmpty) return;
    
    double runningBalance = 0.0;
    List<ClientLedgerEntry> currentCycleMovements = [];
    DateTime? cycleOpenedAt;

    for (final movement in movements) {
      final previousBalance = runningBalance;
      runningBalance += movement.amount;

      // Detectar apertura de ciclo: balance pasa de ~0 a != 0
      if (_isZero(previousBalance) && !_isZero(runningBalance) && cycleOpenedAt == null) {
        cycleOpenedAt = movement.date;
        currentCycleMovements = [movement];
      } 
      // Ciclo ya abierto, agregar movimiento
      else if (cycleOpenedAt != null) {
        currentCycleMovements.add(movement);
        
        // Detectar cierre automático: balance vuelve a ~0
        if (_isZero(runningBalance)) {
          final cycle = await _buildCycle(
            clientId: clientId,
            clientName: clientName,
            currency: currency,
            movements: currentCycleMovements,
            openedAt: cycleOpenedAt,
            closedAt: movement.date,
            netBalance: runningBalance,
            status: 'CLOSED',
            closureType: 'AUTO',
          );
          
          // Guardar snapshot si no existe ya
          await _saveSnapshotIfNeeded(cycle);
          
          cycles.add(cycle);
          
          // Resetear para siguiente ciclo
          cycleOpenedAt = null;
          currentCycleMovements = [];
        }
      }
    }

    // Si queda ciclo OPEN al final, agregarlo
    if (cycleOpenedAt != null && currentCycleMovements.isNotEmpty) {
      final cycle = await _buildCycle(
        clientId: clientId,
        clientName: clientName,
        currency: currency,
        movements: currentCycleMovements,
        openedAt: cycleOpenedAt,
        closedAt: null,
        netBalance: runningBalance,
        status: 'OPEN',
        closureType: null,
      );
      cycles.add(cycle);
    }
  }
  
  /// Elimina todos los cierres manuales (útil para reset/debug)
  Future<void> clearAllManualClosures() async {
    await _loadManualClosuresIfNeeded();
    _manualClosures.clear();
    await _persistManualClosures();
    notifyListeners();
  }
  
  /// Calcula el saldo activo de un cliente (solo negocios abiertos)
  /// 
  /// Este método retorna el balance actual del cliente excluyendo
  /// saldos de negocios cerrados manualmente.
  Future<double> getActiveBalance(String clientId, String currency) async {
    // Obtener los ciclos del cliente
    final cycles = await getCyclesForClient(clientId, '', currency);
    
    // Sumar balances de ciclos abiertos
    double activeBalance = 0.0;
    for (final cycle in cycles) {
      if (cycle.isOpen) {
        activeBalance += cycle.netBalance;
      }
    }
    
    return activeBalance;
  }
  
  /// Calcula el saldo residual de un cliente (suma de balances finales de cierres manuales)
  /// 
  /// Este método retorna la suma de balances finales de todos los negocios
  /// cerrados manualmente que aún no han sido liquidados.
  Future<double> getResidualBalance(String clientId, String currency) async {
    await _loadManualClosuresIfNeeded();
    
    // Sumar balances finales de cierres manuales
    double residualBalance = 0.0;
    for (final closure in _manualClosures) {
      if (closure.clientId == clientId && closure.currency == currency) {
        residualBalance += closure.finalBalance;
      }
    }
    
    return residualBalance;
  }
  
  /// Obtiene los cierres manuales de un cliente para una moneda específica
  /// 
  /// Útil para mostrar desglose de residual en la UI
  Future<List<ManualCycleClosure>> getManualClosures(String clientId, String currency) async {
    await _loadManualClosuresIfNeeded();
    return _manualClosures
        .where((c) => c.clientId == clientId && c.currency == currency)
        .toList()
      ..sort((a, b) => b.closedAt.compareTo(a.closedAt)); // Más reciente primero
  }
}
