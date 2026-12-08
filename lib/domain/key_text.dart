import 'exam.dart';
import 'sheet_layout.dart';

/// The result of reading a typed or pasted key.
class KeyParse {
  const KeyParse(this.items, this.errors);

  /// One entry per question the text mentioned, by question index. Questions
  /// it did not mention are absent.
  final Map<int, KeyItem> items;
  final List<String> errors;

  bool get ok => errors.isEmpty;
}

/// Reads an answer key typed the way teachers write one.
///
/// * In order: `ABCDA BCDDA` (spaces and commas ignored).
/// * Numbered: `1A 2C 3B`, `1. A, 2) C`, `14-D` — numbers may skip or come
///   in any order.
/// * `(AB)` or `[AB]`: either answer is accepted.
/// * `*`: the question is dropped, everyone gets the marks.
/// * `-`, `_` or `?` in an in-order key: the question is left out.
KeyParse parseKeyText(
  String text, {
  required int questions,
  required int options,
}) {
  final letters = optionLetters.substring(0, options);
  final items = <int, KeyItem>{};
  final errors = <String>[];
  final src = text.toUpperCase();
  final numbered = RegExp(r'\d').hasMatch(src);

  KeyItem? token(String t, int q) {
    if (t == '*') return const KeyItem(dropped: true);
    if (!numbered && (t == '-' || t == '_' || t == '?')) return const KeyItem();
    final set = <int>{};
    for (final ch in t.replaceAll(RegExp(r'[()\[\]]'), '').split('')) {
      final i = letters.indexOf(ch);
      if (i < 0) {
        errors.add('Question ${q + 1}: "$ch" is not one of $letters.');
        return null;
      }
      set.add(i);
    }
    return KeyItem(accepted: set);
  }

  final answer = r'(\*|\([A-Z]+\)|\[[A-Z]+\]|[A-Z])';
  if (numbered) {
    final pair = RegExp('(\\d+)\\s*[.):\\-]?\\s*$answer');
    var consumed = src;
    for (final m in pair.allMatches(src)) {
      final q = int.parse(m[1]!) - 1;
      consumed = consumed.replaceFirst(m[0]!, ' ');
      if (q < 0 || q >= questions) {
        errors.add('Question ${q + 1} is not on a $questions-question sheet.');
        continue;
      }
      if (items.containsKey(q)) errors.add('Question ${q + 1} is given twice.');
      final item = token(m[2]!, q);
      if (item != null) items[q] = item;
    }
    final leftover = consumed.replaceAll(RegExp(r'[\s,;]'), '');
    if (leftover.isNotEmpty) {
      errors.add(
        'Could not read "${leftover.length > 12 ? '${leftover.substring(0, 12)}…' : leftover}".',
      );
    }
  } else {
    final tokens = RegExp('$answer|[-_?]|\\S')
        .allMatches(src.replaceAll(RegExp(r'[\s,;]'), ''))
        .map((m) => m[0]!)
        .toList();
    if (tokens.length > questions) {
      errors.add('${tokens.length} answers for a $questions-question sheet.');
    }
    for (var q = 0; q < tokens.length && q < questions; q++) {
      final item = token(tokens[q], q);
      if (item != null) items[q] = item;
    }
  }
  return KeyParse(items, errors);
}

/// Writes a key back out in the in-order form [parseKeyText] reads.
String keyToText(List<KeyItem> key) {
  final b = StringBuffer();
  for (var q = 0; q < key.length; q++) {
    final k = key[q];
    if (k.dropped) {
      b.write('*');
    } else if (k.accepted.isEmpty) {
      b.write('-');
    } else if (k.accepted.length == 1) {
      b.write(optionLetters[k.accepted.single]);
    } else {
      b.write(
        '(${(k.accepted.toList()..sort()).map((i) => optionLetters[i]).join()})',
      );
    }
    if (q % 5 == 4 && q != key.length - 1) b.write(' ');
  }
  return b.toString();
}

/// Reads topic ranges, one per line or separated by `;`:
/// `1-20 Physics`, `21-35 Chemistry`, `36 Biology`.
/// Returns topic per question index, and errors for bad or overlapping ranges.
(Map<int, String>, List<String>) parseTopicText(
  String text, {
  required int questions,
}) {
  final topics = <int, String>{};
  final errors = <String>[];
  final line = RegExp(r'^(\d+)\s*(?:(?:-|–|to)\s*(\d+))?\s*[:.]?\s*(.+)$');
  for (final raw in text.split(RegExp(r'[\n;]'))) {
    final s = raw.trim();
    if (s.isEmpty) continue;
    final m = line.firstMatch(s);
    if (m == null) {
      errors.add('"$s": write it like "1-20 Physics".');
      continue;
    }
    final from = int.parse(m[1]!);
    final to = int.parse(m[2] ?? m[1]!);
    final name = m[3]!.trim();
    if (from < 1 || to > questions || from > to) {
      errors.add('"$s": questions run from 1 to $questions.');
      continue;
    }
    for (var q = from - 1; q < to; q++) {
      if (topics.containsKey(q)) {
        errors.add('Question ${q + 1} is in "${topics[q]}" and "$name".');
      }
      topics[q] = name;
    }
  }
  return (topics, errors);
}

/// Writes per-question topics back out as ranges.
String topicsToText(List<KeyItem> key) {
  final lines = <String>[];
  var q = 0;
  while (q < key.length) {
    final t = key[q].topic;
    var end = q;
    while (end + 1 < key.length && key[end + 1].topic == t) {
      end++;
    }
    if (t.isNotEmpty) {
      lines.add(end == q ? '${q + 1} $t' : '${q + 1}-${end + 1} $t');
    }
    q = end + 1;
  }
  return lines.join('\n');
}
