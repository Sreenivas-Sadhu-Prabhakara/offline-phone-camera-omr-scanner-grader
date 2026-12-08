import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:omr_grader/domain/exam.dart';
import 'package:omr_grader/domain/export.dart';
import 'package:omr_grader/domain/grading.dart';
import 'package:omr_grader/domain/marks.dart';

ScannedSheet sheet(String roll, List<String> answers, {String name = ''}) =>
    ScannedSheet(
      id: 's$roll',
      roll: roll,
      name: name,
      answers: [
        for (final a in answers)
          [
            for (final ch in a.split(''))
              if (ch != '.') 'ABCD'.indexOf(ch),
          ],
      ],
      scannedAt: DateTime(2026, 12, 1),
    );

/// 20-question sheet; questions 1-6 used: key A B C D (AB) *, rest left out.
Exam exam({
  Scheme scheme = const Scheme(correct: 1200, wrong: 300),
  List<ScannedSheet> sheets = const [],
}) {
  final key = List<KeyItem>.filled(20, const KeyItem());
  key[0] = const KeyItem(accepted: {0}, topic: 'Physics');
  key[1] = const KeyItem(accepted: {1}, topic: 'Physics');
  key[2] = const KeyItem(accepted: {2}, topic: 'Chemistry');
  key[3] = const KeyItem(accepted: {3}, topic: 'Chemistry');
  key[4] = const KeyItem(accepted: {0, 1}, topic: 'Chemistry');
  key[5] = const KeyItem(dropped: true, topic: 'Physics');
  return Exam(
    id: 'x1',
    name: 'Weekly 12',
    templateId: 'abcd-20',
    createdAt: DateTime(2026, 12, 1),
    key: key,
    scheme: scheme,
    sheets: sheets,
  );
}

void main() {
  test('outcomes and marks under +4 / -1', () {
    final e = exam();
    // A right, B wrong (C), C blank, D double, (AB) answered B = right, dropped.
    final g = grade(e, sheet('1', ['A', 'C', '.', 'AD', 'B', '.']));
    expect(g.outcomes.take(6), [
      Outcome.correct,
      Outcome.wrong,
      Outcome.blank,
      Outcome.multiple,
      Outcome.correct,
      Outcome.dropped,
    ]);
    expect(g.outcomes.skip(6).every((o) => o == Outcome.excluded), isTrue);
    // 4 - 1 + 0 - 1 + 4 + 4
    expect(g.total, 10 * marksUnit);
    expect(g.topicScores['Physics'], 7 * marksUnit);
    expect(g.topicScores['Chemistry'], 3 * marksUnit);
    expect(e.maxMarks, 24 * marksUnit);
  });

  test('double marks graded as blank when the scheme says so', () {
    final e = exam(
      scheme: const Scheme(correct: 1200, wrong: 300, multipleIsWrong: false),
    );
    final g = grade(e, sheet('1', ['AD', 'A', 'C', 'D', 'A', '.']));
    // 0 (double as blank) - 1 + 4 + 4 + 4 + 4
    expect(g.total, 15 * marksUnit);
  });

  test('a sheet with fewer answers than the key grades the rest as blank', () {
    final g = grade(exam(), sheet('1', ['A']));
    expect(g.outcomes[1], Outcome.blank);
    expect(g.total, 8 * marksUnit);
  });

  test('rank list shares ranks on ties and skips the next', () {
    final e = exam(
      sheets: [
        sheet('104', ['A', 'B', 'C', 'D', 'A', '.']), // 24
        sheet('101', ['A', 'B', 'C', 'A', '.', '.']), // 4+4+4-1+0+4 = 15
        sheet('103', ['A', 'B', 'C', '.', 'C', '.']), // 4+4+4+0-1+4 = 15
        sheet('102', ['C', 'C', 'C', 'C', 'C', 'C']), // -1-1+4-1-1+4 = 4
      ],
    );
    final rows = rankList(e);
    expect([for (final r in rows) r.rank], [1, 2, 2, 4]);
    expect(
      [for (final r in rows) r.graded.sheet.roll],
      ['104', '101', '103', '102'],
    );
    final s = summarise(rows);
    expect(s.highest, 24 * marksUnit);
    expect(s.lowest, 4 * marksUnit);
    expect(s.median, 15 * marksUnit);
    expect(s.sum, 58 * marksUnit);
  });

  test('item analysis: counts, facility, discrimination and key check', () {
    // Q4 is keyed D but the strong students all chose B: a likely key typo.
    final e = exam(
      sheets: [
        sheet('1', ['A', 'B', 'C', 'B', 'A', '.']),
        sheet('2', ['A', 'B', 'C', 'B', 'B', '.']),
        sheet('3', ['A', 'B', 'D', 'B', 'A', '.']),
        sheet('4', ['A', 'C', 'D', 'D', 'C', '.']),
        sheet('5', ['B', 'C', '.', 'D', 'C', '.']),
        sheet('6', ['C', 'AB', '.', 'D', '.', '.']),
      ],
    );
    final rows = rankList(e);
    final stats = questionStats(e, rows);
    final q1 = stats[0];
    expect(q1.optionCounts, [4, 1, 1, 0]);
    expect(q1.correct, 4);
    expect(q1.facility, closeTo(4 / 6, 1e-9));
    // top 27% of 6 rounds to 2: both top got Q1 right, bottom two did not.
    expect(q1.discrimination, 1.0);
    expect(q1.suspicious, isFalse);

    final q2 = stats[1];
    expect(q2.multiple, 1);
    expect(q2.optionCounts, [1, 4, 2, 0]);

    final q4 = stats[3];
    expect(q4.discrimination, lessThan(0));
    expect(q4.suspicious, isTrue);

    expect(stats[5].discrimination, isNull, reason: 'dropped question');
    expect(stats[10].key.counts, isFalse);
  });

  test('no discrimination with fewer than four students', () {
    final e = exam(
      sheets: [
        sheet('1', ['A']),
        sheet('2', ['B']),
      ],
    );
    expect(questionStats(e, rankList(e)).first.discrimination, isNull);
  });

  test('topic analysis: class average and weak students', () {
    final e = exam(
      sheets: [
        sheet('1', ['A', 'B', 'C', 'D', 'A', '.']), // Physics 12/12, Chem 12/12
        sheet('2', [
          'C',
          'C',
          'C',
          'D',
          'A',
          '.',
        ]), // Physics -1-1+4 = 2, Chem 12
      ],
    );
    final topics = topicStats(e, rankList(e));
    expect(topics.map((t) => t.topic), ['Physics', 'Chemistry']);
    final physics = topics.first;
    expect(physics.questions, 3);
    expect(physics.maxPerStudent, 12 * marksUnit);
    expect(physics.classTotal, 14 * marksUnit);
    expect(physics.average, closeTo(14 / 24, 1e-9));
    expect(physics.weakest, ['2']);
    expect(topics.last.weakest, isEmpty);
  });

  test('re-scanning a roll replaces the earlier sheet', () {
    final e = exam(
      sheets: [
        sheet('7', ['A']),
      ],
    );
    final (next, replaced) = e.withSheet(
      ScannedSheet(
        id: 'new',
        roll: '7',
        answers: const [
          [1],
        ],
        scannedAt: DateTime(2026),
      ),
    );
    expect(replaced?.id, 's7');
    expect(next.sheets.single.id, 'new');
    // An unreadable roll never replaces anyone.
    final (n2, r2) = next.withSheet(
      ScannedSheet(
        id: 'q',
        roll: '7?',
        answers: const [],
        scannedAt: DateTime(2026),
      ),
    );
    expect(r2, isNull);
    expect(n2.sheets.length, 2);
  });

  test('book survives a JSON round trip', () {
    final e = exam(
      sheets: [
        sheet('1', ['A', 'AB', '.'], name: 'Asha'),
      ],
    );
    final book = const Book().withExam(e);
    final back = Book.fromJson(jsonDecode(jsonEncode(book.toJson())));
    final e2 = back.exams.single;
    expect(e2.name, 'Weekly 12');
    expect(e2.key[4].accepted, {0, 1});
    expect(e2.key[5].dropped, isTrue);
    expect(e2.key[0].topic, 'Physics');
    expect(e2.scheme.wrong, 300);
    expect(e2.sheets.single.answers, [
      [0],
      [0, 1],
      <int>[],
    ]);
    expect(e2.sheets.single.name, 'Asha');
    expect(grade(e2, e2.sheets.single).total, grade(e, e.sheets.single).total);
    expect(() => Book.fromJson('nonsense'), throwsFormatException);
  });

  test('rank list CSV', () {
    final e = exam(
      sheets: [
        sheet('104', ['A', 'B', 'C', 'D', 'A', '.'], name: '=HYPERLINK("x")'),
        sheet('102', ['C', 'C', 'C', 'C', 'C', 'C'], name: 'Ravi, K'),
      ],
    );
    final lines = rankListCsv(e).trim().split('\r\n');
    expect(
      lines[0],
      startsWith(
        'Rank,Roll,Name,Marks,Out of,Correct,Wrong,Blank,Multiple,'
        'Topic: Physics,Topic: Chemistry,Q1,Q2,Q3,Q4,Q5,Q6',
      ),
    );
    expect(
      lines[1],
      '1,104,"\'=HYPERLINK(""x"")",24,24,5,0,0,0,12,12,A,B,C,D,A,',
    );
    expect(lines[2], '2,102,"Ravi, K",4,24,1,4,0,0,2,2,C,C,C,C,C,C');
  });

  test('question analysis CSV', () {
    final e = exam(
      sheets: [
        sheet('1', ['A', 'B', 'C', 'D', 'A', '.']),
      ],
    );
    final lines = questionStatsCsv(e).trim().split('\r\n');
    expect(lines.length, 7);
    expect(lines[1], '1,Physics,A,1,0,0,0,100.0,,,1,0,0,0');
    expect(lines[5], startsWith('5,Chemistry,AB,1'));
    expect(lines[6], startsWith('6,Physics,dropped,'));
  });
}
