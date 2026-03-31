import 'dart:convert';

/// Application settings persisted locally.
/// These settings do not alter existing business logic; they are stored for UX and future use.
class AppSettings {
  // General
  final String exportDisplayName; // Name to show in exports
  final String dateFormat; // e.g. 'dd/MM/yyyy'
  final String language; // e.g. 'es'
  final bool timezoneAuto; // informational

  // Currency & Calculations
  final String primaryCurrency; // 'CUP' | 'USD'
  final bool allowBothCurrencies;
  final double defaultCupRate; // e.g. 487
  final double defaultPercent; // e.g. 6.0 means 6%

  // Payment Tables
  final bool autocompleteTableNameWithClient;
  final bool rememberLastPaymentType;
  final bool autoCreateFirstRow;

  // History
  final bool dedupeHistory;
  final bool separateByClient;
  final bool separateByCurrency;
  final bool sortByDateDesc;

  // Export
  final String exportFormat; // 'png' | 'pdf'
  final bool includeLogo;
  final bool includeDateAndClient;
  final bool exportThemeDark;

  // Appearance (informational/preferences)
  final bool preferDarkMode;

  // Security
  final bool pinEnabled; // Require PIN on app launch
  final bool biometricEnabled; // Allow biometric authentication

  // Meta
  final DateTime createdAt;
  final DateTime updatedAt;

  const AppSettings({
    // General
    required this.exportDisplayName,
    required this.dateFormat,
    required this.language,
    required this.timezoneAuto,
    // Currency & Calculations
    required this.primaryCurrency,
    required this.allowBothCurrencies,
    required this.defaultCupRate,
    required this.defaultPercent,
    // Payment Tables
    required this.autocompleteTableNameWithClient,
    required this.rememberLastPaymentType,
    required this.autoCreateFirstRow,
    // History
    required this.dedupeHistory,
    required this.separateByClient,
    required this.separateByCurrency,
    required this.sortByDateDesc,
    // Export
    required this.exportFormat,
    required this.includeLogo,
    required this.includeDateAndClient,
    required this.exportThemeDark,
    // Appearance
    required this.preferDarkMode,
    // Security
    required this.pinEnabled,
    required this.biometricEnabled,
    // Meta
    required this.createdAt,
    required this.updatedAt,
  });

  factory AppSettings.defaults() => AppSettings(
        exportDisplayName: '',
        dateFormat: 'dd/MM/yyyy',
        language: 'es',
        timezoneAuto: true,
        primaryCurrency: 'CUP',
        allowBothCurrencies: true,
        defaultCupRate: 487,
        defaultPercent: 6,
        autocompleteTableNameWithClient: true,
        rememberLastPaymentType: true,
        autoCreateFirstRow: false,
        dedupeHistory: true,
        separateByClient: false,
        separateByCurrency: false,
        sortByDateDesc: true,
        exportFormat: 'png',
        includeLogo: true,
        includeDateAndClient: true,
        exportThemeDark: true,
        preferDarkMode: true,
        pinEnabled: false,
        biometricEnabled: false,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

  AppSettings copyWith({
    String? exportDisplayName,
    String? dateFormat,
    String? language,
    bool? timezoneAuto,
    String? primaryCurrency,
    bool? allowBothCurrencies,
    double? defaultCupRate,
    double? defaultPercent,
    bool? autocompleteTableNameWithClient,
    bool? rememberLastPaymentType,
    bool? autoCreateFirstRow,
    bool? dedupeHistory,
    bool? separateByClient,
    bool? separateByCurrency,
    bool? sortByDateDesc,
    String? exportFormat,
    bool? includeLogo,
    bool? includeDateAndClient,
    bool? exportThemeDark,
    bool? preferDarkMode,
    bool? pinEnabled,
    bool? biometricEnabled,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => AppSettings(
        exportDisplayName: exportDisplayName ?? this.exportDisplayName,
        dateFormat: dateFormat ?? this.dateFormat,
        language: language ?? this.language,
        timezoneAuto: timezoneAuto ?? this.timezoneAuto,
        primaryCurrency: primaryCurrency ?? this.primaryCurrency,
        allowBothCurrencies: allowBothCurrencies ?? this.allowBothCurrencies,
        defaultCupRate: defaultCupRate ?? this.defaultCupRate,
        defaultPercent: defaultPercent ?? this.defaultPercent,
        autocompleteTableNameWithClient: autocompleteTableNameWithClient ?? this.autocompleteTableNameWithClient,
        rememberLastPaymentType: rememberLastPaymentType ?? this.rememberLastPaymentType,
        autoCreateFirstRow: autoCreateFirstRow ?? this.autoCreateFirstRow,
        dedupeHistory: dedupeHistory ?? this.dedupeHistory,
        separateByClient: separateByClient ?? this.separateByClient,
        separateByCurrency: separateByCurrency ?? this.separateByCurrency,
        sortByDateDesc: sortByDateDesc ?? this.sortByDateDesc,
        exportFormat: exportFormat ?? this.exportFormat,
        includeLogo: includeLogo ?? this.includeLogo,
        includeDateAndClient: includeDateAndClient ?? this.includeDateAndClient,
        exportThemeDark: exportThemeDark ?? this.exportThemeDark,
        preferDarkMode: preferDarkMode ?? this.preferDarkMode,
        pinEnabled: pinEnabled ?? this.pinEnabled,
        biometricEnabled: biometricEnabled ?? this.biometricEnabled,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  Map<String, dynamic> toJson() => {
        'export_display_name': exportDisplayName,
        'date_format': dateFormat,
        'language': language,
        'timezone_auto': timezoneAuto,
        'primary_currency': primaryCurrency,
        'allow_both_currencies': allowBothCurrencies,
        'default_cup_rate': defaultCupRate,
        'default_percent': defaultPercent,
        'autocomplete_table_name_with_client': autocompleteTableNameWithClient,
        'remember_last_payment_type': rememberLastPaymentType,
        'auto_create_first_row': autoCreateFirstRow,
        'dedupe_history': dedupeHistory,
        'separate_by_client': separateByClient,
        'separate_by_currency': separateByCurrency,
        'sort_by_date_desc': sortByDateDesc,
        'export_format': exportFormat,
        'include_logo': includeLogo,
        'include_date_and_client': includeDateAndClient,
        'export_theme_dark': exportThemeDark,
        'prefer_dark_mode': preferDarkMode,
        'pin_enabled': pinEnabled,
        'biometric_enabled': biometricEnabled,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  static AppSettings fromJson(Map<String, dynamic> json) => AppSettings(
        exportDisplayName: (json['export_display_name'] as String?) ?? '',
        dateFormat: (json['date_format'] as String?) ?? 'dd/MM/yyyy',
        language: (json['language'] as String?) ?? 'es',
        timezoneAuto: (json['timezone_auto'] as bool?) ?? true,
        primaryCurrency: (json['primary_currency'] as String?) ?? 'CUP',
        allowBothCurrencies: (json['allow_both_currencies'] as bool?) ?? true,
        defaultCupRate: (json['default_cup_rate'] as num?)?.toDouble() ?? 487,
        defaultPercent: (json['default_percent'] as num?)?.toDouble() ?? 6,
        autocompleteTableNameWithClient: (json['autocomplete_table_name_with_client'] as bool?) ?? true,
        rememberLastPaymentType: (json['remember_last_payment_type'] as bool?) ?? true,
        autoCreateFirstRow: (json['auto_create_first_row'] as bool?) ?? false,
        dedupeHistory: (json['dedupe_history'] as bool?) ?? true,
        separateByClient: (json['separate_by_client'] as bool?) ?? false,
        separateByCurrency: (json['separate_by_currency'] as bool?) ?? false,
        sortByDateDesc: (json['sort_by_date_desc'] as bool?) ?? true,
        exportFormat: (json['export_format'] as String?) ?? 'png',
        includeLogo: (json['include_logo'] as bool?) ?? true,
        includeDateAndClient: (json['include_date_and_client'] as bool?) ?? true,
        exportThemeDark: (json['export_theme_dark'] as bool?) ?? true,
        preferDarkMode: (json['prefer_dark_mode'] as bool?) ?? true,
        pinEnabled: (json['pin_enabled'] as bool?) ?? false,
        biometricEnabled: (json['biometric_enabled'] as bool?) ?? false,
        createdAt: DateTime.tryParse((json['created_at'] as String?) ?? '') ?? DateTime.now(),
        updatedAt: DateTime.tryParse((json['updated_at'] as String?) ?? '') ?? DateTime.now(),
      );

  static AppSettings? fromJsonString(String? source) {
    if (source == null || source.isEmpty) return null;
    try {
      final map = jsonDecode(source) as Map<String, dynamic>;
      return AppSettings.fromJson(map);
    } catch (_) {
      return null;
    }
  }

  String toJsonString() => jsonEncode(toJson());
}
