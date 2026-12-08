// Writes the printable sheets for the explainer site from the same layout
// the scanner reads: dart run tool/make_sheets.dart
import 'dart:io';

import 'package:omr_grader/domain/sheet_layout.dart';
import 'package:omr_grader/domain/sheet_svg.dart';

void main() {
  for (final t in SheetTemplate.all) {
    final file = File('docs/sheets/omr-sheet-${t.id}.svg');
    file.writeAsStringSync(sheetSvg(t));
    stdout.writeln('wrote ${file.path}');
  }
}
