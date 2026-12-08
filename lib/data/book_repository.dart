import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/exam.dart';

/// Reads and writes every test, key and scanned sheet to the phone's own
/// storage, as one JSON document under one key.
///
/// There is no server and no sync. Nothing in this class opens a socket.
class BookRepository {
  BookRepository(SharedPreferences prefs) : _prefs = prefs;

  /// For a phone that would not hand over its storage. The app still scans
  /// and grades; it just cannot keep anything, and says so.
  BookRepository.unavailable() : _prefs = null;

  static const String storageKey = 'omr_grader.book.v1';

  /// A document that could not be read is moved here instead of being
  /// overwritten by the next save, so it can still be recovered by hand.
  static const String unreadableKey = 'omr_grader.book.unreadable';

  final SharedPreferences? _prefs;

  bool get isPersistent => _prefs != null;

  Book load() {
    final raw = _prefs?.getString(storageKey);
    if (raw == null || raw.isEmpty) return Book.empty;
    try {
      return Book.fromJson(jsonDecode(raw));
    } on Object {
      _prefs?.setString(unreadableKey, raw);
      return Book.empty;
    }
  }

  Future<bool> save(Book book) async {
    final prefs = _prefs;
    if (prefs == null) return false;
    return prefs.setString(storageKey, jsonEncode(book.toJson()));
  }
}
