import 'exam.dart';

enum Outcome { correct, wrong, blank, multiple, dropped, excluded }

/// One student's marked-up sheet.
class Graded {
  const Graded({
    required this.sheet,
    required this.outcomes,
    required this.total,
    required this.topicScores,
  });

  final ScannedSheet sheet;
  final List<Outcome> outcomes;

  /// In marks units (see `marks.dart`).
  final int total;

  /// Marks units per topic ('' = untagged questions).
  final Map<String, int> topicScores;

  int count(Outcome o) => outcomes.where((x) => x == o).length;
}

Outcome outcomeOf(KeyItem key, List<int> marked) {
  if (!key.counts) return Outcome.excluded;
  if (key.dropped) return Outcome.dropped;
  if (marked.isEmpty) return Outcome.blank;
  if (marked.length > 1) return Outcome.multiple;
  return key.accepted.contains(marked.single) ? Outcome.correct : Outcome.wrong;
}

int marksFor(Outcome o, Scheme s) => switch (o) {
  Outcome.correct || Outcome.dropped => s.correct,
  Outcome.wrong => -s.wrong,
  Outcome.blank => -s.blank,
  Outcome.multiple => s.multipleIsWrong ? -s.wrong : -s.blank,
  Outcome.excluded => 0,
};

Graded grade(Exam exam, ScannedSheet sheet) {
  final outcomes = <Outcome>[];
  final topics = <String, int>{};
  var total = 0;
  for (var q = 0; q < exam.key.length; q++) {
    final k = exam.key[q];
    final marked = q < sheet.answers.length ? sheet.answers[q] : const <int>[];
    final o = outcomeOf(k, marked);
    outcomes.add(o);
    if (o == Outcome.excluded) continue;
    final m = marksFor(o, exam.scheme);
    total += m;
    topics[k.topic] = (topics[k.topic] ?? 0) + m;
  }
  return Graded(
    sheet: sheet,
    outcomes: outcomes,
    total: total,
    topicScores: topics,
  );
}

class RankRow {
  const RankRow(this.rank, this.graded);
  final int rank;
  final Graded graded;
}

/// Everyone, best first. Equal totals share a rank and the next rank skips
/// ("1, 2, 2, 4"); within a tie, more correct answers then roll number decide
/// only the order on the page, not the rank.
List<RankRow> rankList(Exam exam) {
  final graded = [for (final s in exam.sheets) grade(exam, s)]
    ..sort((a, b) {
      final byTotal = b.total.compareTo(a.total);
      if (byTotal != 0) return byTotal;
      final byCorrect = b
          .count(Outcome.correct)
          .compareTo(a.count(Outcome.correct));
      if (byCorrect != 0) return byCorrect;
      return a.sheet.roll.compareTo(b.sheet.roll);
    });
  final rows = <RankRow>[];
  for (var i = 0; i < graded.length; i++) {
    final rank = i > 0 && graded[i].total == graded[i - 1].total
        ? rows[i - 1].rank
        : i + 1;
    rows.add(RankRow(rank, graded[i]));
  }
  return rows;
}

/// Class-level summary of totals.
class Summary {
  const Summary({
    required this.count,
    this.highest = 0,
    this.lowest = 0,
    this.sum = 0,
    this.median = 0,
  });
  final int count;
  final int highest;
  final int lowest;
  final int sum;

  /// In units; an even count's half-unit (1/600 mark) is dropped, which no
  /// two-decimal display can show anyway.
  final int median;
}

Summary summarise(List<RankRow> rows) {
  if (rows.isEmpty) return const Summary(count: 0);
  final totals = [for (final r in rows) r.graded.total]..sort();
  final n = totals.length;
  return Summary(
    count: n,
    highest: totals.last,
    lowest: totals.first,
    sum: totals.fold(0, (a, b) => a + b),
    median: n.isOdd
        ? totals[n ~/ 2]
        : (totals[n ~/ 2 - 1] + totals[n ~/ 2]) ~/ 2,
  );
}

/// Item analysis for one question.
class QuestionStats {
  const QuestionStats({
    required this.question,
    required this.key,
    required this.optionCounts,
    required this.correct,
    required this.wrong,
    required this.blank,
    required this.multiple,
    required this.students,
    this.discrimination,
  });

  final int question;
  final KeyItem key;

  /// How many students marked each option (counting every bubble of a
  /// multiple mark).
  final List<int> optionCounts;
  final int correct, wrong, blank, multiple, students;

  /// Share correct in the top 27% minus share correct in the bottom 27%, by
  /// total score: -1..1. Null with fewer than 4 students or for a dropped or
  /// left-out question.
  final double? discrimination;

  double get facility => students == 0 ? 0 : correct / students;

  /// Worth a second look: weaker students do better than stronger ones, or
  /// a wrong option is more popular than the keyed one. Usually a key typo
  /// or an ambiguous question.
  bool get suspicious {
    if (!key.counts || key.dropped || students < 4) return false;
    if ((discrimination ?? 0) < 0) return true;
    var keyed = 0, bestWrong = 0;
    for (var o = 0; o < optionCounts.length; o++) {
      if (key.accepted.contains(o)) {
        keyed += optionCounts[o];
      } else if (optionCounts[o] > bestWrong) {
        bestWrong = optionCounts[o];
      }
    }
    return bestWrong > keyed;
  }
}

List<QuestionStats> questionStats(Exam exam, List<RankRow> rows) {
  final n = rows.length;
  // Top and bottom 27%, rounded; at least one student each from n = 4.
  final g = n >= 4 ? (n * 27 + 50) ~/ 100 : 0;
  final upper = rows.take(g).toList();
  final lower = rows.skip(n - g).toList();
  final options = exam.template.options;
  return [
    for (var q = 0; q < exam.key.length; q++)
      () {
        final counts = List.filled(options, 0);
        var c = 0, w = 0, b = 0, m = 0;
        for (final r in rows) {
          final marked = q < r.graded.sheet.answers.length
              ? r.graded.sheet.answers[q]
              : const <int>[];
          for (final o in marked) {
            if (o >= 0 && o < options) counts[o]++;
          }
          switch (r.graded.outcomes[q]) {
            case Outcome.correct:
              c++;
            case Outcome.wrong:
              w++;
            case Outcome.blank:
              b++;
            case Outcome.multiple:
              m++;
            case Outcome.dropped || Outcome.excluded:
              break;
          }
        }
        double? d;
        final k = exam.key[q];
        if (g > 0 && k.counts && !k.dropped) {
          int right(List<RankRow> group) => group
              .where((r) => r.graded.outcomes[q] == Outcome.correct)
              .length;
          d = (right(upper) - right(lower)) / g;
        }
        return QuestionStats(
          question: q,
          key: k,
          optionCounts: counts,
          correct: c,
          wrong: w,
          blank: b,
          multiple: m,
          students: n,
          discrimination: d,
        );
      }(),
  ];
}

/// Class performance on one topic.
class TopicStats {
  const TopicStats({
    required this.topic,
    required this.questions,
    required this.maxPerStudent,
    required this.classTotal,
    required this.students,
    required this.weakest,
  });

  final String topic;
  final int questions;

  /// Marks units available in this topic to one student.
  final int maxPerStudent;

  /// Marks units scored in this topic by the whole class.
  final int classTotal;
  final int students;

  /// Rolls of students scoring under 40% of the topic's marks, worst first.
  final List<String> weakest;

  /// Class average as a share of the topic's marks; can be negative under
  /// negative marking.
  double get average => students == 0 || maxPerStudent == 0
      ? 0
      : classTotal / (students * maxPerStudent);
}

List<TopicStats> topicStats(Exam exam, List<RankRow> rows) {
  final order = <String>[];
  final qs = <String, int>{};
  for (final k in exam.key) {
    if (!k.counts) continue;
    if (!qs.containsKey(k.topic)) order.add(k.topic);
    qs[k.topic] = (qs[k.topic] ?? 0) + 1;
  }
  return [
    for (final t in order)
      () {
        final max = qs[t]! * exam.scheme.correct;
        final scored = [
          for (final r in rows)
            (r.graded.sheet.roll, r.graded.topicScores[t] ?? 0),
        ];
        final weak = scored.where((s) => s.$2 * 10 < max * 4).toList()
          ..sort((a, b) => a.$2.compareTo(b.$2));
        return TopicStats(
          topic: t,
          questions: qs[t]!,
          maxPerStudent: max,
          classTotal: scored.fold(0, (a, s) => a + s.$2),
          students: rows.length,
          weakest: [for (final s in weak) s.$1],
        );
      }(),
  ];
}
