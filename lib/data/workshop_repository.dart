import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/model.dart';

/// Reads and writes the whole workshop — jobs, settings and scan log — to the
/// phone's own storage, as one JSON document under one key.
///
/// There is no server and no sync. Nothing in this class opens a socket.
class WorkshopRepository {
  WorkshopRepository(SharedPreferences prefs) : _prefs = prefs;

  /// For a phone that would not hand over its storage, and for tests. The
  /// app still runs; it just cannot keep anything, and says so.
  WorkshopRepository.unavailable() : _prefs = null;

  /// Versioned, so a future format change can migrate instead of guessing.
  static const String storageKey = 'wipboard.workshop.v1';

  final SharedPreferences? _prefs;

  bool get isPersistent => _prefs != null;

  /// A missing or corrupt document opens as an empty workshop rather than an
  /// error screen; the corrupt text is kept under a side key so it is not
  /// lost by the next save.
  Workshop load() {
    final raw = _prefs?.getString(storageKey);
    if (raw == null || raw.isEmpty) return Workshop.empty;
    try {
      return Workshop.fromJson(jsonDecode(raw));
    } on FormatException {
      _prefs?.setString('$storageKey.unreadable', raw);
      return Workshop.empty;
    } on TypeError {
      _prefs?.setString('$storageKey.unreadable', raw);
      return Workshop.empty;
    }
  }

  /// Returns false if the platform refused to store it.
  Future<bool> save(Workshop shop) async {
    final prefs = _prefs;
    if (prefs == null) return false;
    return prefs.setString(storageKey, jsonEncode(shop.toJson()));
  }

  Future<bool> clear() async => await _prefs?.remove(storageKey) ?? true;
}
