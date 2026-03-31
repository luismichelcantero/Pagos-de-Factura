import 'dart:convert';

enum PaymentType { cup, usd }

class PaymentTableModel {
  final String id;
  final String clientId;
  final String tableName;
  final DateTime date;
  final PaymentType paymentType; // cup or usd
  final double percentApplied;
  final double? cupRateApplied; // only if paymentType == cup
  final double totalBaseUsd;
  final double totalPlusPercentUsd;
  final double? totalFinalCup; // if CUP
  final double? totalFinalUsd; // if USD
  final DateTime createdAt;

  const PaymentTableModel({
    required this.id,
    required this.clientId,
    required this.tableName,
    required this.date,
    required this.paymentType,
    required this.percentApplied,
    required this.cupRateApplied,
    required this.totalBaseUsd,
    required this.totalPlusPercentUsd,
    required this.totalFinalCup,
    required this.totalFinalUsd,
    required this.createdAt,
  });

  PaymentTableModel copyWith({
    String? id,
    String? clientId,
    String? tableName,
    DateTime? date,
    PaymentType? paymentType,
    double? percentApplied,
    double? cupRateApplied,
    double? totalBaseUsd,
    double? totalPlusPercentUsd,
    double? totalFinalCup,
    double? totalFinalUsd,
    DateTime? createdAt,
  }) => PaymentTableModel(
        id: id ?? this.id,
        clientId: clientId ?? this.clientId,
        tableName: tableName ?? this.tableName,
        date: date ?? this.date,
        paymentType: paymentType ?? this.paymentType,
        percentApplied: percentApplied ?? this.percentApplied,
        cupRateApplied: cupRateApplied ?? this.cupRateApplied,
        totalBaseUsd: totalBaseUsd ?? this.totalBaseUsd,
        totalPlusPercentUsd: totalPlusPercentUsd ?? this.totalPlusPercentUsd,
        totalFinalCup: totalFinalCup ?? this.totalFinalCup,
        totalFinalUsd: totalFinalUsd ?? this.totalFinalUsd,
        createdAt: createdAt ?? this.createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'client_id': clientId,
        'table_name': tableName,
        'date': date.toIso8601String(),
        'payment_type': paymentType.name,
        'percent_applied': percentApplied,
        'cup_rate_applied': cupRateApplied,
        'total_base_usd': totalBaseUsd,
        'total_plus_percent_usd': totalPlusPercentUsd,
        'total_final_cup': totalFinalCup,
        'total_final_usd': totalFinalUsd,
        'created_at': createdAt.toIso8601String(),
      };

  static PaymentTableModel fromJson(Map<String, dynamic> json) =>
      PaymentTableModel(
        id: json['id'] as String,
        clientId: json['client_id'] as String,
        tableName: json['table_name'] as String,
        date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
        paymentType: (json['payment_type'] as String) == 'cup'
            ? PaymentType.cup
            : PaymentType.usd,
        percentApplied: (json['percent_applied'] as num).toDouble(),
        cupRateApplied: (json['cup_rate_applied'] as num?)?.toDouble(),
        totalBaseUsd: (json['total_base_usd'] as num).toDouble(),
        totalPlusPercentUsd:
            (json['total_plus_percent_usd'] as num).toDouble(),
        totalFinalCup: (json['total_final_cup'] as num?)?.toDouble(),
        totalFinalUsd: (json['total_final_usd'] as num?)?.toDouble(),
        createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
            DateTime.now(),
      );

  static List<PaymentTableModel> listFromJsonString(String? source) {
    if (source == null || source.isEmpty) return [];
    try {
      final List<dynamic> raw = jsonDecode(source) as List<dynamic>;
      return raw
          .whereType<Map<String, dynamic>>()
          .map(PaymentTableModel.fromJson)
          .toList(growable: false);
    } catch (_) {
      return [];
    }
  }
}
