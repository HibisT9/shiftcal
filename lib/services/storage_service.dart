import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/shift_entry.dart';
import '../models/shift_pattern.dart';
import '../models/shift_type.dart';
import '../utils/constants.dart';

/// Persistent storage service backed by [SharedPreferences].
///
/// All complex objects are JSON-encoded before storage and decoded on retrieval.
/// Callers must call [initialize] before using any other method.
class StorageService {
  // Singleton
  static final StorageService instance = StorageService._();
  StorageService._();

  SharedPreferences? _prefs;

  SharedPreferences get _requirePrefs {
    final prefs = _prefs;
    if (prefs == null) {
      throw StateError(
        'StorageService.initialize() must be called before accessing storage.',
      );
    }
    return prefs;
  }

  // ---------------------------------------------------------------------------
  // Lifecycle
  // ---------------------------------------------------------------------------

  /// Initialises the underlying [SharedPreferences] instance.
  /// Must be awaited in [main] before the app starts.
  Future<void> initialize() async {
    _prefs = await SharedPreferences.getInstance();
  }

  // ---------------------------------------------------------------------------
  // ShiftTypes
  // ---------------------------------------------------------------------------

  Future<void> saveShiftTypes(List<ShiftType> types) async {
    final encoded = jsonEncode(types.map((t) => t.toJson()).toList());
    await _requirePrefs.setString(AppConstants.keyShiftTypes, encoded);
  }

  Future<List<ShiftType>> loadShiftTypes() async {
    final raw = _requirePrefs.getString(AppConstants.keyShiftTypes);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => ShiftType.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  // ---------------------------------------------------------------------------
  // ShiftPatterns
  // ---------------------------------------------------------------------------

  Future<void> savePatterns(List<ShiftPattern> patterns) async {
    final encoded = jsonEncode(patterns.map((p) => p.toJson()).toList());
    await _requirePrefs.setString(AppConstants.keyPatterns, encoded);
  }

  Future<List<ShiftPattern>> loadPatterns() async {
    final raw = _requirePrefs.getString(AppConstants.keyPatterns);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => ShiftPattern.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  // ---------------------------------------------------------------------------
  // Manual Entries
  // ---------------------------------------------------------------------------

  Future<void> saveManualEntries(Map<String, ShiftEntry> entries) async {
    final jsonMap = entries.map(
      (key, entry) => MapEntry(key, entry.toJson()),
    );
    final encoded = jsonEncode(jsonMap);
    await _requirePrefs.setString(AppConstants.keyManualEntries, encoded);
  }

  Future<Map<String, ShiftEntry>> loadManualEntries() async {
    final raw = _requirePrefs.getString(AppConstants.keyManualEntries);
    if (raw == null || raw.isEmpty) return {};
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return map.map(
        (key, value) => MapEntry(
          key,
          ShiftEntry.fromJson(value as Map<String, dynamic>),
        ),
      );
    } catch (_) {
      return {};
    }
  }

  // ---------------------------------------------------------------------------
  // Generic settings
  // ---------------------------------------------------------------------------

  /// Saves a primitive [value] (bool, int, double, String) under [key].
  /// For complex objects, the caller should pass a JSON-encoded String.
  Future<void> saveSetting(String key, dynamic value) async {
    final prefs = _requirePrefs;
    if (value is bool) {
      await prefs.setBool(key, value);
    } else if (value is int) {
      await prefs.setInt(key, value);
    } else if (value is double) {
      await prefs.setDouble(key, value);
    } else if (value is String) {
      await prefs.setString(key, value);
    } else if (value == null) {
      await prefs.remove(key);
    } else {
      // Fallback: encode as JSON string.
      await prefs.setString(key, jsonEncode(value));
    }
  }

  /// Loads a setting stored under [key], returning [defaultValue] if absent.
  Future<dynamic> loadSetting(String key, {dynamic defaultValue}) async {
    final prefs = _requirePrefs;
    final value = prefs.get(key);
    return value ?? defaultValue;
  }

  // ---------------------------------------------------------------------------
  // Backup & Restore
  // ---------------------------------------------------------------------------

  /// Exports all relevant app data as a single JSON-compatible map.
  Future<Map<String, dynamic>> exportAllData() async {
    final prefs = _requirePrefs;
    final keys = prefs.getKeys();
    final data = <String, dynamic>{};
    for (final key in keys) {
      data[key] = prefs.get(key);
    }
    return data;
  }

  /// Imports data from a JSON map, overwriting existing local data.
  Future<void> importAllData(Map<String, dynamic> data) async {
    final prefs = _requirePrefs;
    for (final entry in data.entries) {
      final key = entry.key;
      final value = entry.value;
      if (value is bool) {
        await prefs.setBool(key, value);
      } else if (value is int) {
        await prefs.setInt(key, value);
      } else if (value is double) {
        await prefs.setDouble(key, value);
      } else if (value is String) {
        await prefs.setString(key, value);
      } else if (value is List) {
        // SharedPreferences only supports List<String>
        await prefs.setStringList(key, value.map((e) => e.toString()).toList());
      }
    }
  }
}
