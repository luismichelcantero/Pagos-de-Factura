import 'dart:convert';

class UserProfile {
  final String id;
  final String fullName;
  final String? alias;
  final String? pinHash;
  final DateTime createdAt;

  const UserProfile({
    required this.id,
    required this.fullName,
    this.alias,
    this.pinHash,
    required this.createdAt,
  });

  UserProfile copyWith({
    String? id,
    String? fullName,
    String? alias,
    String? pinHash,
    DateTime? createdAt,
  }) => UserProfile(
        id: id ?? this.id,
        fullName: fullName ?? this.fullName,
        alias: alias ?? this.alias,
        pinHash: pinHash ?? this.pinHash,
        createdAt: createdAt ?? this.createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'full_name': fullName,
        'alias': alias,
        'pin_hash': pinHash,
        'created_at': createdAt.toIso8601String(),
      };

  static UserProfile fromJson(Map<String, dynamic> json) => UserProfile(
        id: json['id'] as String,
        fullName: json['full_name'] as String,
        alias: json['alias'] as String?,
        pinHash: json['pin_hash'] as String?,
        createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
            DateTime.now(),
      );

  static List<UserProfile> listFromJsonString(String? source) {
    if (source == null || source.isEmpty) return [];
    try {
      final List<dynamic> raw = jsonDecode(source) as List<dynamic>;
      return raw
          .whereType<Map<String, dynamic>>()
          .map(UserProfile.fromJson)
          .toList(growable: false);
    } catch (_) {
      return [];
    }
  }
}
