import 'dart:convert';

/// Representa un pago adelantado (cliente da dinero antes de crear tabla)
class AdvancePayment {
  final String id;
  final String clientId;
  final double amount;
  final String currency; // 'USD' o 'CUP'
  final DateTime date;
  final String? notes;
  final DateTime createdAt;

  const AdvancePayment({
    required this.id,
    required this.clientId,
    required this.amount,
    required this.currency,
    required this.date,
    this.notes,
    required this.createdAt,
  });

  AdvancePayment copyWith({
    String? id,
    String? clientId,
    double? amount,
    String? currency,
    DateTime? date,
    String? notes,
    DateTime? createdAt,
  }) => AdvancePayment(
        id: id ?? this.id,
        clientId: clientId ?? this.clientId,
        amount: amount ?? this.amount,
        currency: currency ?? this.currency,
        date: date ?? this.date,
        notes: notes ?? this.notes,
        createdAt: createdAt ?? this.createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'client_id': clientId,
        'amount': amount,
        'currency': currency,
        'date': date.toIso8601String(),
        'notes': notes,
        'created_at': createdAt.toIso8601String(),
      };

  static AdvancePayment fromJson(Map<String, dynamic> json) => AdvancePayment(
        id: json['id'] as String,
        clientId: json['client_id'] as String,
        amount: (json['amount'] as num).toDouble(),
        currency: json['currency'] as String? ?? 'USD', // Default USD para compatibilidad
        date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
        notes: json['notes'] as String?,
        createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
            DateTime.now(),
      );

  static List<AdvancePayment> listFromJsonString(String? source) {
    if (source == null || source.isEmpty) return [];
    try {
      final List<dynamic> raw = jsonDecode(source) as List<dynamic>;
      return raw
          .whereType<Map<String, dynamic>>()
          .map(AdvancePayment.fromJson)
          .toList(); // Lista modificable
    } catch (_) {
      return [];
    }
  }
}

/// Representa el uso del saldo a favor al crear una tabla
class SaldoUsage {
  final String id;
  final String clientId;
  final String paymentTableId; // [Uso interno] Tabla donde se aplicó el saldo
  final double amountUsed;
  final String currency; // 'USD' o 'CUP'
  final DateTime date;
  final DateTime createdAt;

  const SaldoUsage({
    required this.id,
    required this.clientId,
    required this.paymentTableId,
    required this.amountUsed,
    required this.currency,
    required this.date,
    required this.createdAt,
  });

  SaldoUsage copyWith({
    String? id,
    String? clientId,
    String? paymentTableId,
    double? amountUsed,
    String? currency,
    DateTime? date,
    DateTime? createdAt,
  }) => SaldoUsage(
        id: id ?? this.id,
        clientId: clientId ?? this.clientId,
        paymentTableId: paymentTableId ?? this.paymentTableId,
        amountUsed: amountUsed ?? this.amountUsed,
        currency: currency ?? this.currency,
        date: date ?? this.date,
        createdAt: createdAt ?? this.createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'client_id': clientId,
        'payment_table_id': paymentTableId,
        'amount_used': amountUsed,
        'currency': currency,
        'date': date.toIso8601String(),
        'created_at': createdAt.toIso8601String(),
      };

  static SaldoUsage fromJson(Map<String, dynamic> json) => SaldoUsage(
        id: json['id'] as String,
        clientId: json['client_id'] as String,
        paymentTableId: json['payment_table_id'] as String,
        amountUsed: (json['amount_used'] as num).toDouble(),
        currency: json['currency'] as String? ?? 'USD', // Default USD para compatibilidad
        date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
        createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
            DateTime.now(),
      );

  static List<SaldoUsage> listFromJsonString(String? source) {
    if (source == null || source.isEmpty) return [];
    try {
      final List<dynamic> raw = jsonDecode(source) as List<dynamic>;
      return raw
          .whereType<Map<String, dynamic>>()
          .map(SaldoUsage.fromJson)
          .toList(); // Lista modificable
    } catch (_) {
      return [];
    }
  }
}
