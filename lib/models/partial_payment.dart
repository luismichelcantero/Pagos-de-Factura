import 'package:pago_de_facturas/models/payment_table.dart';

class PartialPayment {
  final String id;
  final String clientId;
  final String paymentTableId; // [Uso interno] ID de tabla relacionada (legacy)
  final DateTime date;
  final double amount;
  final PaymentType currency; // CUP o USD
  final DateTime createdAt;

  PartialPayment({
    required this.id,
    required this.clientId,
    required this.paymentTableId,
    required this.date,
    required this.amount,
    required this.currency,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'clientId': clientId,
    'paymentTableId': paymentTableId,
    'date': date.toIso8601String(),
    'amount': amount,
    'currency': currency.name,
    'createdAt': createdAt.toIso8601String(),
  };

  factory PartialPayment.fromJson(Map<String, dynamic> json) => PartialPayment(
    id: json['id'] as String,
    clientId: json['clientId'] as String,
    paymentTableId: json['paymentTableId'] as String? ?? '', // backwards compatibility
    date: DateTime.parse(json['date'] as String),
    amount: (json['amount'] as num).toDouble(),
    currency: PaymentType.values.firstWhere(
      (e) => e.name == (json['currency'] as String? ?? 'cup'),
      orElse: () => PaymentType.cup, // default para datos antiguos
    ),
    createdAt: DateTime.parse(json['createdAt'] as String),
  );

  PartialPayment copyWith({
    String? id,
    String? clientId,
    String? paymentTableId,
    DateTime? date,
    double? amount,
    PaymentType? currency,
    DateTime? createdAt,
  }) => PartialPayment(
    id: id ?? this.id,
    clientId: clientId ?? this.clientId,
    paymentTableId: paymentTableId ?? this.paymentTableId,
    date: date ?? this.date,
    amount: amount ?? this.amount,
    currency: currency ?? this.currency,
    createdAt: createdAt ?? this.createdAt,
  );
}
