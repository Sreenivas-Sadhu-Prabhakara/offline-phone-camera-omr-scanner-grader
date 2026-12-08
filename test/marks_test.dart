import 'package:flutter_test/flutter_test.dart';
import 'package:omr_grader/domain/marks.dart';

void main() {
  test('parses whole, decimal, fraction and mixed marks exactly', () {
    expect(parseMarks('4'), 1200);
    expect(parseMarks('+4'), 1200);
    expect(parseMarks('1'), 300);
    expect(parseMarks('0.25'), 75);
    expect(parseMarks('0.5'), 150);
    expect(parseMarks('-1'), -300);
    expect(parseMarks('−1'), -300);
    expect(parseMarks('1/3'), 100);
    expect(parseMarks('2/3'), 200);
    expect(parseMarks('1 1/2'), 450);
    expect(parseMarks('0'), 0);
  });

  test('rejects text and values it cannot hold exactly', () {
    expect(parseMarks(''), isNull);
    expect(parseMarks('abc'), isNull);
    expect(parseMarks('1/7'), isNull);
    expect(parseMarks('1/0'), isNull);
    expect(parseMarks('0.125'), isNull);
    expect(parseMarks('99999'), isNull);
  });

  test('thirds add up exactly where decimals would drift', () {
    // 300 wrong answers at -1/3 is exactly -100 marks.
    final third = parseMarks('1/3')!;
    expect(formatMarks(-third * 300), '-100');
  });

  test('formats units for display', () {
    expect(formatMarks(1200), '4');
    expect(formatMarks(75), '0.25');
    expect(formatMarks(100), '0.33');
    expect(formatMarks(200), '0.67');
    expect(formatMarks(-375), '-1.25');
    expect(formatMarks(0), '0');
    expect(formatMarks(299), '1');
  });
}
