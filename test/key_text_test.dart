import 'package:flutter_test/flutter_test.dart';
import 'package:omr_grader/domain/exam.dart';
import 'package:omr_grader/domain/key_text.dart';

void main() {
  test('reads an in-order key, ignoring spaces and commas', () {
    final p = parseKeyText('ABCD a,b c d', questions: 10, options: 4);
    expect(p.ok, isTrue);
    expect(p.items.length, 8);
    expect(p.items[0]!.accepted, {0});
    expect(p.items[5]!.accepted, {1});
    expect(p.items.containsKey(8), isFalse);
  });

  test('reads numbered keys in any order and any punctuation', () {
    final p = parseKeyText(
      '3C 1. A, 2) B\n10-D 5:a',
      questions: 10,
      options: 4,
    );
    expect(p.ok, isTrue, reason: p.errors.join());
    expect(p.items.keys.toSet(), {0, 1, 2, 4, 9});
    expect(p.items[2]!.accepted, {2});
    expect(p.items[9]!.accepted, {3});
    expect(p.items[4]!.accepted, {0});
  });

  test('either-answer, dropped and left-out questions', () {
    final p = parseKeyText('(AB)*-[CD]', questions: 4, options: 4);
    expect(p.ok, isTrue);
    expect(p.items[0]!.accepted, {0, 1});
    expect(p.items[1]!.dropped, isTrue);
    expect(p.items[2]!.counts, isFalse);
    expect(p.items[3]!.accepted, {2, 3});
  });

  test('reports letters past the sheet\'s options, overflows and repeats', () {
    expect(
      parseKeyText('ABE', questions: 5, options: 4).errors.single,
      contains('"E"'),
    );
    expect(
      parseKeyText('ABCDE', questions: 4, options: 5).errors.single,
      contains('5 answers'),
    );
    expect(
      parseKeyText('1A 1B', questions: 4, options: 4).errors.single,
      contains('twice'),
    );
    expect(
      parseKeyText('7A', questions: 4, options: 4).errors.single,
      contains('not on'),
    );
    expect(parseKeyText('1A 2B zz', questions: 4, options: 4).ok, isFalse);
  });

  test('key text round-trips', () {
    final key = [
      const KeyItem(accepted: {0}),
      const KeyItem(accepted: {1, 3}),
      const KeyItem(dropped: true),
      const KeyItem(),
      const KeyItem(accepted: {4}),
      const KeyItem(accepted: {2}),
    ];
    final text = keyToText(key);
    expect(text, 'A(BD)*-E C');
    final back = parseKeyText(text, questions: 6, options: 5);
    expect(back.ok, isTrue);
    for (var q = 0; q < 6; q++) {
      expect(back.items[q]!.accepted, key[q].accepted);
      expect(back.items[q]!.dropped, key[q].dropped);
    }
  });

  test('topic ranges', () {
    final (topics, errors) = parseTopicText(
      '1-3 Physics\n4 to 5 Chemistry; 6: Biology',
      questions: 8,
    );
    expect(errors, isEmpty);
    expect(
      [for (var q = 0; q < 8; q++) topics[q]],
      [
        'Physics',
        'Physics',
        'Physics',
        'Chemistry',
        'Chemistry',
        'Biology',
        null,
        null,
      ],
    );
  });

  test('topic range errors', () {
    expect(parseTopicText('Physics', questions: 5).$2.single, contains('like'));
    expect(
      parseTopicText('3-9 Physics', questions: 5).$2.single,
      contains('1 to 5'),
    );
    expect(
      parseTopicText('1-3 A\n3-4 B', questions: 5).$2.single,
      contains('Question 3'),
    );
  });

  test('topics round-trip as ranges', () {
    final key = [
      for (final t in ['P', 'P', 'C', '', 'B', 'B']) KeyItem(topic: t),
    ];
    expect(topicsToText(key), '1-2 P\n3 C\n5-6 B');
  });
}
