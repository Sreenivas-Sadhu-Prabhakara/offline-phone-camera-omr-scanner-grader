import 'package:flutter/foundation.dart';

import '../domain/exam.dart';
import 'book_repository.dart';

/// Holds the tests the app is showing and writes every change straight to the
/// phone. All grading lives in the domain; this only decides when to save.
class BookStore extends ChangeNotifier {
  BookStore(this._repository) : _book = _repository.load();

  final BookRepository _repository;
  Book _book;
  Book get book => _book;

  String? _saveError;
  String? get saveError => _saveError;

  int _sequence = 0;

  String newId(String prefix) {
    _sequence++;
    return '$prefix-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-$_sequence';
  }

  Future<void> _commit(Book next) async {
    _book = next;
    notifyListeners();
    final ok = await _repository.save(next);
    final error = ok ? null : 'This phone would not store the last change.';
    if (error != _saveError) {
      _saveError = error;
      notifyListeners();
    }
  }

  Future<Exam> createExam(String name, String templateId) async {
    final exam = Exam(
      id: newId('x'),
      name: name.trim().isEmpty ? 'Untitled test' : name.trim(),
      templateId: templateId,
      createdAt: DateTime.now(),
    );
    await _commit(_book.withExam(exam));
    return exam;
  }

  Future<void> updateExam(Exam exam) => _commit(_book.withExam(exam));

  Future<void> deleteExam(String id) => _commit(_book.withoutExam(id));

  /// Saves a confirmed sheet. A sheet with the same roll number replaces the
  /// earlier one, which is returned so the UI can say so.
  Future<ScannedSheet?> saveSheet(String examId, ScannedSheet sheet) async {
    final exam = _book.examById(examId);
    if (exam == null) return null;
    final (next, replaced) = exam.withSheet(sheet);
    await _commit(_book.withExam(next));
    return replaced;
  }

  Future<void> deleteSheet(String examId, String sheetId) async {
    final exam = _book.examById(examId);
    if (exam == null) return;
    await _commit(_book.withExam(exam.withoutSheet(sheetId)));
  }
}
