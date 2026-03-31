import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocalStorageService {
  static const String keyUsers = 'db_users';
  static const String keyClients = 'db_clients';
  static const String keyTables = 'db_tables';
  static const String keyRows = 'db_rows';
  static const String keySeeded = 'db_seeded_v1';

  SharedPreferences? _prefs;

  Future<void> init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (e) {
    }
  }

  Future<void> setString(String key, String value) async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      await prefs.setString(key, value);
    } catch (e) {
    }
  }

  String? getString(String key) {
    try {
      final prefs = _prefs;
      return prefs?.getString(key);
    } catch (e) {
      return null;
    }
  }

  Future<void> setJsonList(String key, List<Map<String, dynamic>> list) async {
    await setString(key, jsonEncode(list));
  }

  List<Map<String, dynamic>> getJsonList(String key) {
    final source = getString(key);
    if (source == null || source.isEmpty) return [];
    try {
      final List<dynamic> raw = jsonDecode(source) as List<dynamic>;
      return raw.whereType<Map<String, dynamic>>().toList();
    } catch (e) {
      return [];
    }
  }
}
