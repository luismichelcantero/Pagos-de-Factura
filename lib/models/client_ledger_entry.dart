import 'dart:convert';

/// Tipos de movimientos contables del cliente
enum ClientMovementType {
  /// Cargo generado por una tabla nueva (aumenta deuda del cliente hacia mí)
  charge,
  
  /// Pago recibido del cliente (disminuye deuda del cliente)
  paymentReceived,
  
  /// Saldo a favor del cliente / adelanto (yo le debo al cliente)
  creditGiven,
  
  /// Ajuste manual que aumenta lo que el cliente me debe
  debitAdjustment,
  
  /// Ajuste manual que aumenta lo que yo le debo al cliente
  creditAdjustment,
  
  /// Devolución al cliente (yo le debo)
  refund,
  
  /// Uso de saldo existente del cliente para cubrir una deuda
  balanceApplied,
  
  /// Balance inicial al migrar datos antiguos
  openingBalance,
}

/// Representa un movimiento contable en la cuenta del cliente
/// CONVENCIÓN DE SIGNOS:
/// - amount > 0: el cliente me debe a mí (cargo, ajuste a mi favor)
/// - amount < 0: yo le debo al cliente (pago recibido, crédito, devolución)
/// - Saldo del cliente = suma algebraica de todos sus movimientos
/// - Saldo > 0: cliente me debe
/// - Saldo < 0: yo le debo al cliente
/// - Saldo = 0: estamos saldados
class ClientLedgerEntry {
  final String id;
  final String clientId;
  final DateTime date;
  
  /// Monto del movimiento con signo
  /// Positivo: cliente me debe
  /// Negativo: yo le debo al cliente
  final double amount;
  
  final String currency; // 'USD' o 'CUP'
  final ClientMovementType type;
  final String description;
  
  /// [Uso interno] ID de tabla relacionada si el movimiento fue generado por una tabla
  final String? relatedTableId;
  
  /// Campos para rastreo de migración legacy (evitan duplicados)
  /// Indica si este movimiento proviene de migración de datos antiguos
  final String? legacySource; // 'partial_payment', 'advance_payment', 'saldo_usage'
  final String? legacyId; // ID del registro legacy original
  
  final DateTime createdAt;

  const ClientLedgerEntry({
    required this.id,
    required this.clientId,
    required this.date,
    required this.amount,
    required this.currency,
    required this.type,
    required this.description,
    this.relatedTableId,
    this.legacySource,
    this.legacyId,
    required this.createdAt,
  });

  ClientLedgerEntry copyWith({
    String? id,
    String? clientId,
    DateTime? date,
    double? amount,
    String? currency,
    ClientMovementType? type,
    String? description,
    String? relatedTableId,
    String? legacySource,
    String? legacyId,
    DateTime? createdAt,
  }) => ClientLedgerEntry(
        id: id ?? this.id,
        clientId: clientId ?? this.clientId,
        date: date ?? this.date,
        amount: amount ?? this.amount,
        currency: currency ?? this.currency,
        type: type ?? this.type,
        description: description ?? this.description,
        relatedTableId: relatedTableId ?? this.relatedTableId,
        legacySource: legacySource ?? this.legacySource,
        legacyId: legacyId ?? this.legacyId,
        createdAt: createdAt ?? this.createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'client_id': clientId,
        'date': date.toIso8601String(),
        'amount': amount,
        'currency': currency,
        'type': type.name,
        'description': description,
        'related_table_id': relatedTableId,
        'legacy_source': legacySource,
        'legacy_id': legacyId,
        'created_at': createdAt.toIso8601String(),
      };

  static ClientLedgerEntry fromJson(Map<String, dynamic> json) =>
      ClientLedgerEntry(
        id: json['id'] as String,
        clientId: json['client_id'] as String,
        date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
        amount: (json['amount'] as num).toDouble(),
        currency: json['currency'] as String? ?? 'USD',
        type: ClientMovementType.values.firstWhere(
          (e) => e.name == (json['type'] as String),
          orElse: () => ClientMovementType.openingBalance,
        ),
        description: json['description'] as String? ?? '',
        relatedTableId: json['related_table_id'] as String?,
        legacySource: json['legacy_source'] as String?,
        legacyId: json['legacy_id'] as String?,
        createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
            DateTime.now(),
      );

  static List<ClientLedgerEntry> listFromJsonString(String? source) {
    if (source == null || source.isEmpty) return [];
    try {
      final List<dynamic> raw = jsonDecode(source) as List<dynamic>;
      return raw
          .whereType<Map<String, dynamic>>()
          .map(ClientLedgerEntry.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Helper: Indica si el movimiento aumenta lo que el cliente me debe
  bool get increasesClientDebt => amount > 0;

  /// Helper: Indica si el movimiento disminuye lo que el cliente me debe (o aumenta lo que yo le debo)
  bool get decreasesClientDebt => amount < 0;
}
