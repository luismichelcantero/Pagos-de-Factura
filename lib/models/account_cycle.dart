import 'package:pago_de_facturas/models/client_ledger_entry.dart';

/// Representa un ciclo documental de estado de cuenta del cliente
/// 
/// Un ciclo es un período contable que se abre cuando el balance pasa de 0 a != 0
/// y se cierra cuando vuelve a 0.
/// 
/// DIFERENCIA ENTRE CICLO Y TABLA:
/// - TABLA = operación o negocio puntual
/// - CICLO = expediente completo del período contable abierto/cerrado
/// 
/// Un ciclo puede contener:
/// - Una o varias tablas
/// - Anticipos/pagos adelantados sin tabla
/// - Ajustes y devoluciones
/// - Todo mezclado en el ledger del cliente
class AccountCycle {
  final String id;
  final String clientId;
  final String clientName;
  final String currency; // 'USD' o 'CUP'
  final String status; // 'OPEN' o 'CLOSED'
  final String? closureType; // null para OPEN, 'AUTO' o 'MANUAL' para CLOSED
  final DateTime openedAt;
  final DateTime? closedAt;
  
  /// Fecha del último movimiento en este ciclo
  final DateTime? lastActivityDate;
  
  /// RESUMEN FINANCIERO DEL CICLO
  final double totalCharges;
  final double totalPayments;
  final double totalBalanceApplied;
  final double totalAdjustments;
  final double netBalance; // Balance acumulado final del ciclo
  
  /// IDs de tablas incluidas en este ciclo
  final List<String> tableIds;
  
  /// IDs de movimientos del ledger incluidos en este ciclo
  final List<String> ledgerEntryIds;
  
  /// Movimientos ordenados cronológicamente
  final List<ClientLedgerEntry> movements;
  
  /// Información de tablas asociadas (para UI)
  final List<TableSummary> tablesSummary;

  const AccountCycle({
    required this.id,
    required this.clientId,
    required this.clientName,
    required this.currency,
    required this.status,
    this.closureType,
    required this.openedAt,
    this.closedAt,
    this.lastActivityDate,
    required this.totalCharges,
    required this.totalPayments,
    required this.totalBalanceApplied,
    required this.totalAdjustments,
    required this.netBalance,
    required this.tableIds,
    required this.ledgerEntryIds,
    required this.movements,
    required this.tablesSummary,
  });

  bool get isOpen => status == 'OPEN';
  bool get isClosed => status == 'CLOSED';
  
  int get movementCount => movements.length;
  int get tableCount => tableIds.length;
  
  /// Interpretación del saldo para UI
  String get balanceInterpretation {
    const tolerance = 0.0001;
    if (netBalance.abs() < tolerance) {
      return 'Saldo liquidado';
    } else if (netBalance > 0) {
      return 'Cliente te debe';
    } else {
      return 'Le debes al cliente';
    }
  }
}

/// Resumen de una tabla dentro de un ciclo
class TableSummary {
  final String tableId;
  final String tableName;
  final DateTime date;
  final double totalAmount;
  final double appliedAmount;
  final double remainingAmount;
  final String status; // 'OPEN' o 'CLOSED'

  const TableSummary({
    required this.tableId,
    required this.tableName,
    required this.date,
    required this.totalAmount,
    required this.appliedAmount,
    required this.remainingAmount,
    required this.status,
  });

  bool get isOpen => status == 'OPEN';
  bool get isClosed => status == 'CLOSED';
}

/// Registro persistente de un cierre manual de ciclo
/// 
/// Este registro se guarda cuando el usuario cierra manualmente un negocio/ciclo.
/// Permite que getCyclesForClient respete el cierre manual y no reconstruya
/// el ciclo como OPEN desde el ledger.
class ManualCycleClosure {
  final String id;
  final String clientId;
  final String currency;
  final DateTime openedAt;
  final DateTime closedAt;
  final double finalBalance;
  final List<String> ledgerEntryIds;
  final DateTime? lastActivityDate;

  const ManualCycleClosure({
    required this.id,
    required this.clientId,
    required this.currency,
    required this.openedAt,
    required this.closedAt,
    required this.finalBalance,
    required this.ledgerEntryIds,
    this.lastActivityDate,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'clientId': clientId,
    'currency': currency,
    'openedAt': openedAt.toIso8601String(),
    'closedAt': closedAt.toIso8601String(),
    'finalBalance': finalBalance,
    'ledgerEntryIds': ledgerEntryIds,
    'lastActivityDate': lastActivityDate?.toIso8601String(),
  };

  factory ManualCycleClosure.fromJson(Map<String, dynamic> json) => ManualCycleClosure(
    id: json['id'] as String,
    clientId: json['clientId'] as String,
    currency: json['currency'] as String,
    openedAt: DateTime.parse(json['openedAt'] as String),
    closedAt: DateTime.parse(json['closedAt'] as String),
    finalBalance: (json['finalBalance'] as num).toDouble(),
    ledgerEntryIds: List<String>.from(json['ledgerEntryIds'] as List),
    lastActivityDate: json['lastActivityDate'] != null 
        ? DateTime.parse(json['lastActivityDate'] as String)
        : null,
  );
}
