import 'sheet_layout.dart';

String _n(double v) => v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');

String _escape(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

/// A printable A4 answer sheet for [t], as an SVG document sized in
/// millimetres. Print it at 100% ("actual size"), not "fit to page".
///
/// Option letters sit above each column, never inside a bubble, so an empty
/// bubble is plain white paper to the scanner.
String sheetSvg(SheetTemplate t, {String heading = 'OMR answer sheet'}) {
  const w = SheetTemplate.pageWidth;
  const h = SheetTemplate.pageHeight;
  const r = SheetTemplate.bubbleRadius;
  final b = StringBuffer()
    ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
    ..writeln(
      '<svg xmlns="http://www.w3.org/2000/svg" width="${_n(w)}mm" '
      'height="${_n(h)}mm" viewBox="0 0 ${_n(w)} ${_n(h)}" '
      'font-family="Arial, Helvetica, sans-serif">',
    )
    ..writeln('<rect width="${_n(w)}" height="${_n(h)}" fill="#fff"/>');

  const m = SheetTemplate.markerSize;
  for (final c in SheetTemplate.markers) {
    b.writeln(
      '<rect x="${_n(c.x - m / 2)}" y="${_n(c.y - m / 2)}" '
      'width="${_n(m)}" height="${_n(m)}" fill="#000"/>',
    );
  }

  void text(
    double x,
    double y,
    String s,
    double size, {
    String anchor = 'start',
    String weight = 'normal',
  }) {
    b.writeln(
      '<text x="${_n(x)}" y="${_n(y)}" font-size="${_n(size)}" '
      'text-anchor="$anchor" font-weight="$weight" '
      'dominant-baseline="central" fill="#333">${_escape(s)}</text>',
    );
  }

  void bubble(double x, double y) => b.writeln(
    '<circle cx="${_n(x)}" cy="${_n(y)}" r="${_n(r)}" fill="none" '
    'stroke="#555" stroke-width="0.3"/>',
  );

  text(w / 2, 14, heading, 5, anchor: 'middle', weight: 'bold');
  text(
    w / 2,
    21,
    'Sheet ${t.id} · ${t.label} · fill ONE bubble fully with a dark pen or pencil',
    2.8,
    anchor: 'middle',
  );

  // Write-in fields on the right of the roll block.
  final fieldsLeft =
      SheetTemplate.rollLeft + t.rollDigits * SheetTemplate.rollPitchX + 14;
  for (final (i, label) in ['Name', 'Batch', 'Test', 'Date'].indexed) {
    final y = 50.0 + i * 13;
    text(fieldsLeft, y, label, 3.2);
    b.writeln(
      '<line x1="${_n(fieldsLeft + 16)}" y1="${_n(y + 2)}" x2="186" '
      'y2="${_n(y + 2)}" stroke="#777" stroke-width="0.25"/>',
    );
  }

  if (t.rollDigits > 0) {
    text(SheetTemplate.rollLeft - 6, 32, 'Roll number', 3.2, weight: 'bold');
    for (var c = 0; c < t.rollDigits; c++) {
      final top = t.rollBubble(c, 0);
      b.writeln(
        '<rect x="${_n(top.x - 3)}" y="40" width="6" height="6" fill="none" '
        'stroke="#777" stroke-width="0.25"/>',
      );
      for (var d = 0; d < 10; d++) {
        final p = t.rollBubble(c, d);
        bubble(p.x, p.y);
      }
    }
    for (var d = 0; d < 10; d++) {
      final p = t.rollBubble(0, d);
      text(p.x - 5, p.y, '$d', 2.6, anchor: 'end');
    }
  }

  for (var c = 0; c < t.columns; c++) {
    final first = c * SheetTemplate.maxRowsPerColumn;
    for (var o = 0; o < t.options; o++) {
      final p = t.answerBubble(first, o);
      text(
        p.x,
        p.y - 5,
        optionLetters[o],
        2.8,
        anchor: 'middle',
        weight: 'bold',
      );
    }
  }
  for (var q = 0; q < t.questions; q++) {
    final l = t.questionLabel(q);
    text(l.x, l.y, '${q + 1}', 2.6, anchor: 'end');
    for (var o = 0; o < t.options; o++) {
      final p = t.answerBubble(q, o);
      bubble(p.x, p.y);
    }
  }

  text(
    w / 2,
    h - 6,
    'Open MSME · offline OMR grader · keep the four black squares clear',
    2.4,
    anchor: 'middle',
  );
  b.writeln('</svg>');
  return b.toString();
}
