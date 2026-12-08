/// Marks are kept as whole numbers of 1/300 of a mark.
///
/// 300 divides evenly by 2, 3, 4, 5, 10 and 100, so every scheme a coaching
/// centre actually uses — +4 / −1, +1 / −0.25, +2 / −⅔, +1 / −⅓ — adds up
/// exactly, with no rounding drift across a hundred questions and a few
/// hundred students.
const int marksUnit = 300;

/// Reads "4", "0.25", "-1", "2/3" or "1 1/2". Returns units, or null when the
/// text is not a mark value this scheme can hold exactly.
int? parseMarks(String text) {
  var s = text.trim().replaceAll('−', '-').replaceAll('+', '');
  if (s.isEmpty) return null;
  var sign = 1;
  if (s.startsWith('-')) {
    sign = -1;
    s = s.substring(1).trim();
  }
  int? value;
  final mixed = RegExp(r'^(\d+)\s+(\d+)\s*/\s*(\d+)$').firstMatch(s);
  final frac = RegExp(r'^(\d+)\s*/\s*(\d+)$').firstMatch(s);
  final dec = RegExp(r'^(\d{1,4})(?:\.(\d{1,2}))?$').firstMatch(s);
  if (mixed != null) {
    final f = _fraction(int.parse(mixed[2]!), int.parse(mixed[3]!));
    if (f != null) value = int.parse(mixed[1]!) * marksUnit + f;
  } else if (frac != null) {
    value = _fraction(int.parse(frac[1]!), int.parse(frac[2]!));
  } else if (dec != null) {
    final cents = (dec[2] ?? '').padRight(2, '0');
    value = int.parse(dec[1]!) * marksUnit + int.parse(cents) * 3;
  }
  if (value == null || value > 1000 * marksUnit) return null;
  return sign * value;
}

int? _fraction(int num, int den) {
  if (den == 0 || (num * marksUnit) % den != 0) return null;
  return num * marksUnit ~/ den;
}

/// Shows units as a mark value: whole numbers bare, others to two places.
String formatMarks(int units) {
  final negative = units < 0;
  final u = units.abs();
  final whole = u ~/ marksUnit;
  final rest = u % marksUnit;
  String body;
  if (rest == 0) {
    body = '$whole';
  } else {
    // Round half up to hundredths for display only; totals stay exact.
    final hundredths = (rest * 100 * 2 + marksUnit) ~/ (marksUnit * 2);
    body = hundredths == 100
        ? '${whole + 1}'
        : '$whole.${hundredths.toString().padLeft(2, '0')}';
  }
  return negative ? '-$body' : body;
}
