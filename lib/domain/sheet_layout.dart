import 'geometry.dart';

/// Option letters, in printed order.
const String optionLetters = 'ABCDE';

/// One printable, scannable OMR sheet design.
///
/// Every position is in millimetres on an A4 page, measured from its top-left
/// corner. The same numbers draw the printable sheet ([sheetSvg]) and tell the
/// scanner where to look, so the paper and the reader cannot drift apart.
class SheetTemplate {
  const SheetTemplate({
    required this.id,
    required this.questions,
    required this.options,
    this.rollDigits = 6,
  });

  final String id;
  final int questions;
  final int options;
  final int rollDigits;

  static const double pageWidth = 210;
  static const double pageHeight = 297;

  /// Side of each solid corner square.
  static const double markerSize = 8;

  /// Centres of the four corner squares: top-left, top-right, bottom-right,
  /// bottom-left. The scanner finds these first and maps everything else from
  /// them.
  static const List<Pt> markers = [
    Pt(14, 14),
    Pt(196, 14),
    Pt(196, 283),
    Pt(14, 283),
  ];

  static const double bubbleRadius = 2.3;

  static const double rollLeft = 34;
  static const double rollTop = 52;
  static const double rollPitchX = 7;
  static const double rollPitchY = 6.5;

  static const double answersLeft = 22;
  static const double answersTop = 126;
  static const double answerPitchX = 7;
  static const double answerPitchY = 6.1;
  static const int maxRowsPerColumn = 25;

  /// The sheets this app prints and reads.
  static const List<SheetTemplate> all = [
    SheetTemplate(id: 'abcd-20', questions: 20, options: 4),
    SheetTemplate(id: 'abcd-50', questions: 50, options: 4),
    SheetTemplate(id: 'abcd-100', questions: 100, options: 4),
    SheetTemplate(id: 'abcde-50', questions: 50, options: 5),
  ];

  static SheetTemplate? byId(String id) {
    for (final t in all) {
      if (t.id == id) return t;
    }
    return null;
  }

  String get label =>
      '$questions questions · ${optionLetters.substring(0, options)}';

  int get rowsPerColumn =>
      questions < maxRowsPerColumn ? questions : maxRowsPerColumn;

  int get columns => (questions + maxRowsPerColumn - 1) ~/ maxRowsPerColumn;

  double get columnWidth => 14 + options * answerPitchX;

  double _columnLeft(int question) =>
      answersLeft + (question ~/ maxRowsPerColumn) * columnWidth;

  double _rowY(int question) =>
      answersTop + (question % maxRowsPerColumn) * answerPitchY;

  /// Centre of the bubble for [option] (0 = A) of [question] (0-based).
  Pt answerBubble(int question, int option) =>
      Pt(_columnLeft(question) + 10 + option * answerPitchX, _rowY(question));

  /// Where the question number is printed (right edge, baseline centre).
  Pt questionLabel(int question) =>
      Pt(_columnLeft(question) + 6, _rowY(question));

  /// Centre of the bubble for [digit] in roll-number column [column].
  Pt rollBubble(int column, int digit) =>
      Pt(rollLeft + column * rollPitchX, rollTop + digit * rollPitchY);

  /// Right edge of the rightmost bubble on the sheet; must clear the corner
  /// squares.
  double get rightmostInk =>
      answerBubble(questions - 1, options - 1).x + bubbleRadius;

  double get lowestInk => answerBubble(rowsPerColumn - 1, 0).y + bubbleRadius;
}
