class PaymentRowModel {
  final String id;
  final String tableId;
  final String sender;
  final String receiver;
  final String country;
  final double baseAmountUsd;
  final double amountPlusPercentUsd;
  final double? resultCup;

  const PaymentRowModel({
    required this.id,
    required this.tableId,
    required this.sender,
    required this.receiver,
    required this.country,
    required this.baseAmountUsd,
    required this.amountPlusPercentUsd,
    this.resultCup,
  });

  PaymentRowModel copyWith({
    String? id,
    String? tableId,
    String? sender,
    String? receiver,
    String? country,
    double? baseAmountUsd,
    double? amountPlusPercentUsd,
    double? resultCup,
  }) => PaymentRowModel(
        id: id ?? this.id,
        tableId: tableId ?? this.tableId,
        sender: sender ?? this.sender,
        receiver: receiver ?? this.receiver,
        country: country ?? this.country,
        baseAmountUsd: baseAmountUsd ?? this.baseAmountUsd,
        amountPlusPercentUsd:
            amountPlusPercentUsd ?? this.amountPlusPercentUsd,
        resultCup: resultCup ?? this.resultCup,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'table_id': tableId,
        'sender': sender,
        'receiver': receiver,
        'country': country,
        'base_amount_usd': baseAmountUsd,
        'amount_plus_percent_usd': amountPlusPercentUsd,
        'result_cup': resultCup,
      };

  static PaymentRowModel fromJson(Map<String, dynamic> json) => PaymentRowModel(
        id: json['id'] as String,
        tableId: json['table_id'] as String,
        sender: json['sender'] as String,
        receiver: json['receiver'] as String,
        country: json['country'] as String,
        baseAmountUsd: (json['base_amount_usd'] as num).toDouble(),
        amountPlusPercentUsd:
            (json['amount_plus_percent_usd'] as num).toDouble(),
        resultCup: (json['result_cup'] as num?)?.toDouble(),
      );
}
