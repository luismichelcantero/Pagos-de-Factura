import 'package:pago_de_facturas/models/account_cycle.dart';

/// Snapshot permanente de un ciclo cerrado
/// 
/// Cuando un ciclo se cierra (balance vuelve a 0), se guarda un snapshot
/// para preservar el estado histórico exacto del ciclo.
/// 
/// Esto evita que cambios futuros en datos (ej. eliminar tablas) afecten
/// el historial cerrado.
class AccountCycleSnapshot {
  final String id;
  final String clientId;
  final String clientName;
  final String currency;
  final String closureType; // 'AUTO' o 'MANUAL'
  final DateTime openedAt;
  final DateTime closedAt;
  final DateTime lastActivityDate;
  
  /// Resumen financiero del ciclo cerrado
  final double totalCharges;
  final double totalPayments;
  final double totalBalanceApplied;
  final double totalAdjustments;
  final double finalBalance;
  
  /// Resumen de tablas incluidas (JSON)
  final List<TableSummary> tablesSummary;
  
  /// Resumen de movimientos (cantidad y tipos)
  final int totalMovements;
  final int paymentCount;
  final int chargeCount;
  
  /// Rutas de exportación (opcional)
  final String? exportPdfPath;
  final String? exportImagePath;
  
  /// Fecha de creación del snapshot
  final DateTime createdAt;

  const AccountCycleSnapshot({
    required this.id,
    required this.clientId,
    required this.clientName,
    required this.currency,
    required this.closureType,
    required this.openedAt,
    required this.closedAt,
    required this.lastActivityDate,
    required this.totalCharges,
    required this.totalPayments,
    required this.totalBalanceApplied,
    required this.totalAdjustments,
    required this.finalBalance,
    required this.tablesSummary,
    required this.totalMovements,
    required this.paymentCount,
    required this.chargeCount,
    this.exportPdfPath,
    this.exportImagePath,
    required this.createdAt,
  });

  /// Convierte desde un AccountCycle cerrado
  factory AccountCycleSnapshot.fromCycle(AccountCycle cycle) {
    if (cycle.isOpen) {
      throw Exception('Cannot create snapshot from open cycle');
    }
    
    final payments = cycle.movements.where((m) => 
      m.type.toString().contains('payment') || 
      m.type.toString().contains('balanceApplied')
    ).length;
    
    final charges = cycle.movements.where((m) => 
      m.type.toString().contains('charge')
    ).length;
    
    return AccountCycleSnapshot(
      id: cycle.id,
      clientId: cycle.clientId,
      clientName: cycle.clientName,
      currency: cycle.currency,
      closureType: cycle.closureType ?? 'AUTO',
      openedAt: cycle.openedAt,
      closedAt: cycle.closedAt!,
      lastActivityDate: cycle.closedAt!, // Última actividad es el cierre
      totalCharges: cycle.totalCharges,
      totalPayments: cycle.totalPayments,
      totalBalanceApplied: cycle.totalBalanceApplied,
      totalAdjustments: cycle.totalAdjustments,
      finalBalance: cycle.netBalance,
      tablesSummary: cycle.tablesSummary,
      totalMovements: cycle.movements.length,
      paymentCount: payments,
      chargeCount: charges,
      createdAt: DateTime.now(),
    );
  }

  /// Convierte a JSON para almacenamiento
  Map<String, dynamic> toJson() => {
    'id': id,
    'clientId': clientId,
    'clientName': clientName,
    'currency': currency,
    'closureType': closureType,
    'openedAt': openedAt.toIso8601String(),
    'closedAt': closedAt.toIso8601String(),
    'lastActivityDate': lastActivityDate.toIso8601String(),
    'totalCharges': totalCharges,
    'totalPayments': totalPayments,
    'totalBalanceApplied': totalBalanceApplied,
    'totalAdjustments': totalAdjustments,
    'finalBalance': finalBalance,
    'tablesSummary': tablesSummary.map((t) => {
      'tableId': t.tableId,
      'tableName': t.tableName,
      'date': t.date.toIso8601String(),
      'totalAmount': t.totalAmount,
      'appliedAmount': t.appliedAmount,
      'remainingAmount': t.remainingAmount,
      'status': t.status,
    }).toList(),
    'totalMovements': totalMovements,
    'paymentCount': paymentCount,
    'chargeCount': chargeCount,
    'exportPdfPath': exportPdfPath,
    'exportImagePath': exportImagePath,
    'createdAt': createdAt.toIso8601String(),
  };

  /// Convierte desde JSON
  factory AccountCycleSnapshot.fromJson(Map<String, dynamic> json) {
    final tablesSummaryList = (json['tablesSummary'] as List<dynamic>?)
        ?.map((t) => TableSummary(
              tableId: t['tableId'] as String,
              tableName: t['tableName'] as String,
              date: DateTime.parse(t['date'] as String),
              totalAmount: (t['totalAmount'] as num).toDouble(),
              appliedAmount: (t['appliedAmount'] as num).toDouble(),
              remainingAmount: (t['remainingAmount'] as num).toDouble(),
              status: t['status'] as String,
            ))
        .toList() ?? [];

    return AccountCycleSnapshot(
      id: json['id'] as String,
      clientId: json['clientId'] as String,
      clientName: json['clientName'] as String,
      currency: json['currency'] as String,
      closureType: (json['closureType'] as String?) ?? 'AUTO',
      openedAt: DateTime.parse(json['openedAt'] as String),
      closedAt: DateTime.parse(json['closedAt'] as String),
      lastActivityDate: DateTime.parse(json['lastActivityDate'] as String),
      totalCharges: (json['totalCharges'] as num).toDouble(),
      totalPayments: (json['totalPayments'] as num).toDouble(),
      totalBalanceApplied: (json['totalBalanceApplied'] as num).toDouble(),
      totalAdjustments: (json['totalAdjustments'] as num).toDouble(),
      finalBalance: (json['finalBalance'] as num).toDouble(),
      tablesSummary: tablesSummaryList,
      totalMovements: json['totalMovements'] as int,
      paymentCount: json['paymentCount'] as int,
      chargeCount: json['chargeCount'] as int,
      exportPdfPath: json['exportPdfPath'] as String?,
      exportImagePath: json['exportImagePath'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }

  AccountCycleSnapshot copyWith({
    String? id,
    String? clientId,
    String? clientName,
    String? currency,
    String? closureType,
    DateTime? openedAt,
    DateTime? closedAt,
    DateTime? lastActivityDate,
    double? totalCharges,
    double? totalPayments,
    double? totalBalanceApplied,
    double? totalAdjustments,
    double? finalBalance,
    List<TableSummary>? tablesSummary,
    int? totalMovements,
    int? paymentCount,
    int? chargeCount,
    String? exportPdfPath,
    String? exportImagePath,
    DateTime? createdAt,
  }) {
    return AccountCycleSnapshot(
      id: id ?? this.id,
      clientId: clientId ?? this.clientId,
      clientName: clientName ?? this.clientName,
      currency: currency ?? this.currency,
      closureType: closureType ?? this.closureType,
      openedAt: openedAt ?? this.openedAt,
      closedAt: closedAt ?? this.closedAt,
      lastActivityDate: lastActivityDate ?? this.lastActivityDate,
      totalCharges: totalCharges ?? this.totalCharges,
      totalPayments: totalPayments ?? this.totalPayments,
      totalBalanceApplied: totalBalanceApplied ?? this.totalBalanceApplied,
      totalAdjustments: totalAdjustments ?? this.totalAdjustments,
      finalBalance: finalBalance ?? this.finalBalance,
      tablesSummary: tablesSummary ?? this.tablesSummary,
      totalMovements: totalMovements ?? this.totalMovements,
      paymentCount: paymentCount ?? this.paymentCount,
      chargeCount: chargeCount ?? this.chargeCount,
      exportPdfPath: exportPdfPath ?? this.exportPdfPath,
      exportImagePath: exportImagePath ?? this.exportImagePath,
      createdAt: createdAt ?? this.createdAt,
    );
  }
  
  /// Convierte el snapshot a un AccountCycle para usar en la UI
  AccountCycle toCycle() {
    return AccountCycle(
      id: id,
      clientId: clientId,
      clientName: clientName,
      currency: currency,
      status: 'CLOSED',
      closureType: closureType,
      openedAt: openedAt,
      closedAt: closedAt,
      totalCharges: totalCharges,
      totalPayments: totalPayments,
      totalBalanceApplied: totalBalanceApplied,
      totalAdjustments: totalAdjustments,
      netBalance: finalBalance,
      tableIds: tablesSummary.map((t) => t.tableId).toList(),
      ledgerEntryIds: [], // No necesitamos los IDs para snapshots
      movements: [], // Los snapshots no almacenan movimientos completos
      tablesSummary: tablesSummary,
    );
  }
}
