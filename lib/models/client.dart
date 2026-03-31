import 'dart:convert';

class ClientModel {
  final String id;
  final String fullName;
  final String shortName;
  final String? notes;
  final DateTime createdAt;

  const ClientModel({
    required this.id,
    required this.fullName,
    required this.shortName,
    this.notes,
    required this.createdAt,
  });

  ClientModel copyWith({
    String? id,
    String? fullName,
    String? shortName,
    String? notes,
    DateTime? createdAt,
  }) => ClientModel(
        id: id ?? this.id,
        fullName: fullName ?? this.fullName,
        shortName: shortName ?? this.shortName,
        notes: notes ?? this.notes,
        createdAt: createdAt ?? this.createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'full_name': fullName,
        'short_name': shortName,
        'notes': notes,
        'created_at': createdAt.toIso8601String(),
      };

  static ClientModel fromJson(Map<String, dynamic> json) => ClientModel(
        id: json['id'] as String,
        fullName: json['full_name'] as String,
        shortName: json['short_name'] as String,
        notes: json['notes'] as String?,
        createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
            DateTime.now(),
      );

  static List<ClientModel> listFromJsonString(String? source) {
    if (source == null || source.isEmpty) return [];
    try {
      final List<dynamic> raw = jsonDecode(source) as List<dynamic>;
      return raw
          .whereType<Map<String, dynamic>>()
          .map(ClientModel.fromJson)
          .toList(growable: false);
    } catch (_) {
      return [];
    }
  }
}
