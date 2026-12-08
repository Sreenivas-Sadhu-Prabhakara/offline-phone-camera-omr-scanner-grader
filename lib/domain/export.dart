import 'exam.dart';
import 'grading.dart';
import 'marks.dart';
import 'sheet_layout.dart';

String _cell(Object? v) {
  final s = '${v ?? ''}';
  // A leading =, +, - or @ makes spreadsheets run the cell as a formula.
  final safe = RegExp(r'^[=+@]').hasMatch(s) || RegExp(r'^-[^0-9]').hasMatch(s)
      ? "'$s"
      : s;
  return RegExp(r'[",\n\r]').hasMatch(safe)
      ? '"${safe.replaceAll('"', '""')}"'
      : safe;
}

String _csv(List<List<Object?>> rows) =>
    '${rows.map((r) => r.map(_cell).join(',')).join('\r\n')}\r\n';

String _marked(List<int> m) => m.map((o) => optionLetters[o]).join();

/// Rank list with per-topic marks and every response, one row per student.
String rankListCsv(Exam exam) {
  final rows = rankList(exam);
  final topics = topicStats(exam, rows).map((t) => t.topic).toList();
  return _csv([
    [
      'Rank',
      'Roll',
      'Name',
      'Marks',
      'Out of',
      'Correct',
      'Wrong',
      'Blank',
      'Multiple',
      for (final t in topics) 'Topic: ${t.isEmpty ? '(untagged)' : t}',
      for (var q = 0; q < exam.key.length; q++)
        if (exam.key[q].counts) 'Q${q + 1}',
    ],
    for (final r in rows)
      [
        r.rank,
        r.graded.sheet.roll,
        r.graded.sheet.name,
        formatMarks(r.graded.total),
        formatMarks(exam.maxMarks),
        r.graded.count(Outcome.correct),
        r.graded.count(Outcome.wrong),
        r.graded.count(Outcome.blank),
        r.graded.count(Outcome.multiple),
        for (final t in topics) formatMarks(r.graded.topicScores[t] ?? 0),
        for (var q = 0; q < exam.key.length; q++)
          if (exam.key[q].counts)
            q < r.graded.sheet.answers.length
                ? _marked(r.graded.sheet.answers[q])
                : '',
      ],
  ]);
}

/// One row per question: key, topic, how the class answered.
String questionStatsCsv(Exam exam) {
  final stats = questionStats(exam, rankList(exam));
  final letters = optionLetters.substring(0, exam.template.options).split('');
  return _csv([
    [
      'Question',
      'Topic',
      'Key',
      'Correct',
      'Wrong',
      'Blank',
      'Multiple',
      'Percent correct',
      'Discrimination',
      'Check',
      for (final l in letters) 'Chose $l',
    ],
    for (final s in stats)
      if (s.key.counts)
        [
          s.question + 1,
          s.key.topic,
          s.key.dropped ? 'dropped' : _marked(s.key.accepted.toList()..sort()),
          s.correct,
          s.wrong,
          s.blank,
          s.multiple,
          s.students == 0 ? '' : (s.facility * 100).toStringAsFixed(1),
          s.discrimination?.toStringAsFixed(2) ?? '',
          s.suspicious ? 'check key' : '',
          ...s.optionCounts,
        ],
  ]);
}
