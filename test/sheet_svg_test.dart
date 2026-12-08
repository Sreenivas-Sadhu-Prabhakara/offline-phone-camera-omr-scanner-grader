import 'package:flutter_test/flutter_test.dart';
import 'package:omr_grader/domain/sheet_layout.dart';
import 'package:omr_grader/domain/sheet_svg.dart';

void main() {
  test('the printable sheet has the corner squares and every bubble', () {
    for (final t in SheetTemplate.all) {
      final svg = sheetSvg(t);
      expect(svg, startsWith('<?xml'));
      expect(svg, contains('width="210mm" height="297mm"'));
      expect(RegExp('fill="#000"').allMatches(svg).length, 4, reason: t.id);
      expect(
        RegExp('<circle ').allMatches(svg).length,
        t.questions * t.options + t.rollDigits * 10,
        reason: t.id,
      );
      final first = t.answerBubble(0, 0);
      expect(
        svg,
        contains(
          'cx="${first.x.toStringAsFixed(0)}" cy="${first.y.toStringAsFixed(0)}"',
        ),
      );
    }
  });

  test('a heading is escaped', () {
    expect(
      sheetSvg(SheetTemplate.all.first, heading: 'A & B <test>'),
      contains('A &amp; B &lt;test&gt;'),
    );
  });
}
