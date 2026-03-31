import 'dart:convert';

/// Registra cómo se distribuyó un pago entre tablas abiertas
/// 
/// Este modelo permite rastrear:
/// - Qué monto de cada pago se aplicó a cada tabla
/// - De qué movimiento del ledger proviene (paymentReceived, balanceApplied)
/// - Reconstruir historial completo de aplicaciones
/// - Calcular appliedAmount y remainingAmount de cada tabla
class PaymentAllocation {
  /// ID único de esta asignación
  final String id;
  
  /// Cliente al que pertenece
  final String clientId;
  
  /// Moneda de la asignación
  final String currency;
  
  /// ID de la tabla a la que se aplicó el monto
  final String tableId;
  
  /// ID del movimiento del ledger que generó esta asignación
  final String ledgerEntryId;
  
  /// Tipo de movimiento que generó la asignación
  /// 'paymentReceived', 'balanceApplied', etc.
  final String sourceType;
  
  /// Monto aplicado a esta tabla (siempre positivo)
  final double appliedAmount;
  
  /// Fecha en que se realizó la aplicación
  final DateTime appliedAt;
  
  /// Nota opcional
  final String? note;
  
  /// Fecha de creación del registro
  final DateTime createdAt;
  
  /// Modo de asignación
  /// 'direct': Pago dirigido manualmente a una tabla específica
  /// 'fifo': Pago distribuido automáticamente usando FIFO
  final String allocationMode;

  const PaymentAllocation({
    required this.id,
    required this.clientId,
    required this.currency,
    required this.tableId,
    required this.ledgerEntryId,
    required this.sourceType,
    required this.appliedAmount,
    required this.appliedAt,
    this.note,
    required this.createdAt,
    this.allocationMode = 'fifo',
  });

  PaymentAllocation copyWith({
    String? id,
    String? clientId,
    String? currency,
    String? tableId,
    String? ledgerEntryId,
    String? sourceType,
    double? appliedAmount,
    DateTime? appliedAt,
    String? note,
    DateTime? createdAt,
    String? allocationMode,
  }) => PaymentAllocation(
        id: id ?? this.id,
        clientId: clientId ?? this.clientId,
        currency: currency ?? this.currency,
        tableId: tableId ?? this.tableId,
        ledgerEntryId: ledgerEntryId ?? this.ledgerEntryId,
        sourceType: sourceType ?? this.sourceType,
        appliedAmount: appliedAmount ?? this.appliedAmount,
        appliedAt: appliedAt ?? this.appliedAt,
        note: note ?? this.note,
        createdAt: createdAt ?? this.createdAt,
        allocationMode: allocationMode ?? this.allocationMode,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'client_id': clientId,
        'currency': currency,
        'table_id': tableId,
        'ledger_entry_id': ledgerEntryId,
        'source_type': sourceType,
        'applied_amount': appliedAmount,
        'applied_at': appliedAt.toIso8601String(),
        'note': note,
        'created_at': createdAt.toIso8601String(),
        'allocation_mode': allocationMode,
      };

  static PaymentAllocation fromJson(Map<String, dynamic> json) =>
      PaymentAllocation(
        id: json['id'] as String,
        clientId: json['client_id'] as String,
        currency: json['currency'] as String,
        tableId: json['table_id'] as String,
        ledgerEntryId: json['ledger_entry_id'] as String,
        sourceType: json['source_type'] as String,
        appliedAmount: (json['applied_amount'] as num).toDouble(),
        appliedAt: DateTime.tryParse(json['applied_at'] as String? ?? '') ??
            DateTime.now(),
        note: json['note'] as String?,
        createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
            DateTime.now(),
        allocationMode: (json['allocation_mode'] as String?) ?? 'fifo',
      );

  static List<PaymentAllocation> listFromJsonString(String? source) {
    if (source == null || source.isEmpty) return [];
    try {
      final List<dynamic> raw = jsonDecode(source) as List<dynamic>;
      return raw
          .whereType<Map<String, dynamic>>()
          .map(PaymentAllocation.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }
}

/// Resultado de una previsualización de asignación automática
class AllocationPreview {
  final String tableId;
  final String tableName;
  final double currentRemaining;
  final double amountToApply;
  final double newRemaining;
  final bool willClose;

  const AllocationPreview({
    required this.tableId,
    required this.tableName,
    required this.currentRemaining,
    required this.amountToApply,
    required this.newRemaining,
    required this.willClose,
  });
}

/// Resultado de una asignación ejecutada
class AllocationResult {
  final List<PaymentAllocation> allocations;
  final double totalAllocated;
  final double remainingAmount;
  final int tablesAffected;
  final int tablesClosed;

  const AllocationResult({
    required this.allocations,
    required this.totalAllocated,
    required this.remainingAmount,
    required this.tablesAffected,
    required this.tablesClosed,
  });
}
