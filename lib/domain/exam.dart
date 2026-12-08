import 'marks.dart';
import 'sheet_layout.dart';

/// The key for one question.
class KeyItem {
  const KeyItem({
    this.accepted = const {},
    this.dropped = false,
    this.topic = '',
  });

  /// Options that earn the marks (0 = A). More than one when the paper setter
  /// accepts either answer.
  final Set<int> accepted;

  /// A cancelled question: everyone gets the marks, whatever they marked.
  final bool dropped;

  final String topic;

  /// A question with no accepted option that is not dropped is left out of
  /// the test entirely (a sheet with more bubbles than questions).
  bool get counts => dropped || accepted.isNotEmpty;

  KeyItem copyWith({Set<int>? accepted, bool? dropped, String? topic}) =>
      KeyItem(
        accepted: accepted ?? this.accepted,
        dropped: dropped ?? this.dropped,
        topic: topic ?? this.topic,
      );

  Map<String, Object?> toJson() => {
    'a': accepted.toList()..sort(),
    if (dropped) 'd': true,
    if (topic.isNotEmpty) 't': topic,
  };

  factory KeyItem.fromJson(Object? json) {
    final m = json is Map ? json : const {};
    return KeyItem(
      accepted: {for (final v in (m['a'] as List? ?? const [])) v as int},
      dropped: m['d'] == true,
      topic: m['t'] as String? ?? '',
    );
  }
}

/// How marks are awarded. All values in [marksUnit]s.
class Scheme {
  const Scheme({
    this.correct = marksUnit,
    this.wrong = 0,
    this.blank = 0,
    this.multipleIsWrong = true,
  });

  /// Added for a correct answer.
  final int correct;

  /// Subtracted for a wrong answer (0 for no negative marking).
  final int wrong;

  /// Subtracted for a blank (almost always 0).
  final int blank;

  /// When true, two or more bubbles on one question is graded as a wrong
  /// answer (and loses [wrong]); when false it is graded as blank.
  final bool multipleIsWrong;

  Map<String, Object?> toJson() => {
    'c': correct,
    'w': wrong,
    'b': blank,
    'm': multipleIsWrong,
  };

  factory Scheme.fromJson(Object? json) {
    final m = json is Map ? json : const {};
    return Scheme(
      correct: m['c'] as int? ?? marksUnit,
      wrong: m['w'] as int? ?? 0,
      blank: m['b'] as int? ?? 0,
      multipleIsWrong: m['m'] as bool? ?? true,
    );
  }
}

/// One student's sheet as saved after the teacher confirmed it.
class ScannedSheet {
  const ScannedSheet({
    required this.id,
    required this.roll,
    required this.answers,
    required this.scannedAt,
    this.name = '',
  });

  final String id;
  final String roll;
  final String name;

  /// Bubbles counted as filled, per question.
  final List<List<int>> answers;
  final DateTime scannedAt;

  ScannedSheet copyWith({
    String? roll,
    String? name,
    List<List<int>>? answers,
  }) => ScannedSheet(
    id: id,
    roll: roll ?? this.roll,
    name: name ?? this.name,
    answers: answers ?? this.answers,
    scannedAt: scannedAt,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'r': roll,
    if (name.isNotEmpty) 'n': name,
    'a': answers,
    't': scannedAt.toIso8601String(),
  };

  factory ScannedSheet.fromJson(Object? json) {
    final m = json is Map ? json : const {};
    return ScannedSheet(
      id: m['id'] as String? ?? '',
      roll: m['r'] as String? ?? '',
      name: m['n'] as String? ?? '',
      answers: [
        for (final q in (m['a'] as List? ?? const []))
          [for (final o in (q as List)) o as int],
      ],
      scannedAt: DateTime.tryParse(m['t'] as String? ?? '') ?? DateTime(2000),
    );
  }
}

/// One test: which sheet it is printed on, its key, its marking scheme and
/// every sheet scanned for it.
class Exam {
  Exam({
    required this.id,
    required this.name,
    required this.templateId,
    required this.createdAt,
    List<KeyItem>? key,
    this.scheme = const Scheme(),
    this.sheets = const [],
  }) : key =
           key ?? List.filled(_template(templateId).questions, const KeyItem());

  static SheetTemplate _template(String id) =>
      SheetTemplate.byId(id) ?? SheetTemplate.all.first;

  final String id;
  final String name;
  final String templateId;
  final DateTime createdAt;
  final List<KeyItem> key;
  final Scheme scheme;
  final List<ScannedSheet> sheets;

  SheetTemplate get template => _template(templateId);

  int get keyedQuestions => key.where((k) => k.counts).length;

  int get maxMarks => key.where((k) => k.counts).length * scheme.correct;

  Exam copyWith({
    String? name,
    List<KeyItem>? key,
    Scheme? scheme,
    List<ScannedSheet>? sheets,
  }) => Exam(
    id: id,
    name: name ?? this.name,
    templateId: templateId,
    createdAt: createdAt,
    key: key ?? this.key,
    scheme: scheme ?? this.scheme,
    sheets: sheets ?? this.sheets,
  );

  /// Adds a sheet, replacing any earlier sheet with the same roll number (a
  /// re-scan of the same student). Returns the replaced sheet, if any.
  (Exam, ScannedSheet?) withSheet(ScannedSheet sheet) {
    ScannedSheet? replaced;
    final next = <ScannedSheet>[];
    for (final s in sheets) {
      if (s.id == sheet.id ||
          (s.roll == sheet.roll && !sheet.roll.contains('?'))) {
        replaced ??= s;
      } else {
        next.add(s);
      }
    }
    next.add(sheet);
    return (copyWith(sheets: next), replaced);
  }

  Exam withoutSheet(String sheetId) =>
      copyWith(sheets: sheets.where((s) => s.id != sheetId).toList());

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'tpl': templateId,
    'at': createdAt.toIso8601String(),
    'key': [for (final k in key) k.toJson()],
    'scheme': scheme.toJson(),
    'sheets': [for (final s in sheets) s.toJson()],
  };

  factory Exam.fromJson(Object? json) {
    final m = json is Map ? json : const {};
    final templateId = m['tpl'] as String? ?? SheetTemplate.all.first.id;
    final n = _template(templateId).questions;
    final rawKey = [
      for (final k in (m['key'] as List? ?? const [])) KeyItem.fromJson(k),
    ];
    return Exam(
      id: m['id'] as String? ?? '',
      name: m['name'] as String? ?? '',
      templateId: templateId,
      createdAt: DateTime.tryParse(m['at'] as String? ?? '') ?? DateTime(2000),
      key: [
        for (var i = 0; i < n; i++)
          i < rawKey.length ? rawKey[i] : const KeyItem(),
      ],
      scheme: Scheme.fromJson(m['scheme']),
      sheets: [
        for (final s in (m['sheets'] as List? ?? const []))
          ScannedSheet.fromJson(s),
      ],
    );
  }
}

/// Everything the app keeps: the tests, newest first.
class Book {
  const Book({this.exams = const []});

  static const Book empty = Book();

  final List<Exam> exams;

  Exam? examById(String id) {
    for (final e in exams) {
      if (e.id == id) return e;
    }
    return null;
  }

  Book withExam(Exam exam) {
    final i = exams.indexWhere((e) => e.id == exam.id);
    if (i < 0) return Book(exams: [exam, ...exams]);
    return Book(exams: [...exams]..[i] = exam);
  }

  Book withoutExam(String id) =>
      Book(exams: exams.where((e) => e.id != id).toList());

  Map<String, Object?> toJson() => {
    'v': 1,
    'exams': [for (final e in exams) e.toJson()],
  };

  factory Book.fromJson(Object? json) {
    if (json is! Map) throw const FormatException('not a saved book');
    return Book(
      exams: [
        for (final e in (json['exams'] as List? ?? const [])) Exam.fromJson(e),
      ],
    );
  }
}
