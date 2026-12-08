import 'dart:math' as math;
import 'dart:typed_data';

import 'package:omr_grader/domain/geometry.dart';
import 'package:omr_grader/domain/gray_image.dart';
import 'package:omr_grader/domain/sheet_layout.dart';

/// A fake phone photo of a filled-in sheet, for exercising the real scanner.
///
/// The page is drawn through a perspective map onto a darker "table", with
/// optional uneven lighting and pixel noise, so the scanner meets the same
/// problems it meets in a real photo: a tilted, keystoned sheet, a shadow,
/// printed text next to the bubbles, and pencil that does not fill a bubble.
GrayImage renderSheet(
  SheetTemplate t, {
  Map<int, List<int>> answers = const {},
  String roll = '',
  Map<int, double> faint = const {},
  List<Pt>? pageCorners,
  int width = 1200,
  int height = 1600,
  double shadow = 0,
  int noise = 0,
  double fillRadius = 0.9,
  int seed = 1,
}) {
  const pw = SheetTemplate.pageWidth, ph = SheetTemplate.pageHeight;
  final corners =
      pageCorners ??
      [
        Pt(width * 0.08, height * 0.06),
        Pt(width * 0.92, height * 0.06),
        Pt(width * 0.92, height * 0.94),
        Pt(width * 0.08, height * 0.94),
      ];
  final toImg = Homography.fromPoints(const [
    Pt(0, 0),
    Pt(pw, 0),
    Pt(pw, ph),
    Pt(0, ph),
  ], corners);
  final toSheet = toImg.inverse();
  final px = Float64List(width * height);

  // Table, then paper.
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final s = toSheet.map(Pt(x + 0.5, y + 0.5));
      final onPage = s.x >= 0 && s.x <= pw && s.y >= 0 && s.y <= ph;
      px[y * width + x] = onPage ? 236 : 70;
    }
  }

  /// Paints [value] wherever [inside] holds, within a sheet-space box.
  void paint(
    double x0,
    double y0,
    double x1,
    double y1,
    bool Function(Pt) inside,
    double value,
  ) {
    final box = [Pt(x0, y0), Pt(x1, y0), Pt(x1, y1), Pt(x0, y1)].map(toImg.map);
    final minX = math.max(0, box.map((p) => p.x).reduce(math.min).floor());
    final maxX = math.min(
      width - 1,
      box.map((p) => p.x).reduce(math.max).ceil(),
    );
    final minY = math.max(0, box.map((p) => p.y).reduce(math.min).floor());
    final maxY = math.min(
      height - 1,
      box.map((p) => p.y).reduce(math.max).ceil(),
    );
    for (var y = minY; y <= maxY; y++) {
      for (var x = minX; x <= maxX; x++) {
        if (inside(toSheet.map(Pt(x + 0.5, y + 0.5)))) {
          px[y * width + x] = math.min(px[y * width + x], value);
        }
      }
    }
  }

  const m = SheetTemplate.markerSize / 2;
  for (final c in SheetTemplate.markers) {
    paint(c.x - m, c.y - m, c.x + m, c.y + m, (_) => true, 18);
  }

  const r = SheetTemplate.bubbleRadius;
  void bubble(Pt c, double? fill) {
    paint(c.x - r - 0.3, c.y - r - 0.3, c.x + r + 0.3, c.y + r + 0.3, (p) {
      final d = math.sqrt(math.pow(p.x - c.x, 2) + math.pow(p.y - c.y, 2));
      return (d - r).abs() <= 0.2;
    }, 120);
    if (fill != null) {
      // Pencil: graphite darkness scales with how hard it was pressed.
      final ink = 236 - (236 - 40) * fill;
      paint(c.x - r, c.y - r, c.x + r, c.y + r, (p) {
        final d = math.sqrt(math.pow(p.x - c.x, 2) + math.pow(p.y - c.y, 2));
        return d <= r * fillRadius;
      }, ink);
    }
  }

  // Printed text: the heading, question numbers and write-in lines.
  paint(60, 12, 150, 16, (p) => ((p.x * 1.7).floor()).isEven, 40);
  paint(95, 52, 186, 52.3, (_) => true, 110);
  for (var q = 0; q < t.questions; q++) {
    final l = t.questionLabel(q);
    paint(
      l.x - 2.2,
      l.y - 1.2,
      l.x,
      l.y + 1.2,
      (p) => ((p.x * 3).floor()).isEven,
      60,
    );
    for (var o = 0; o < t.options; o++) {
      final marked = answers[q]?.contains(o) ?? false;
      bubble(t.answerBubble(q, o), marked ? (faint[q] ?? 1.0) : null);
    }
  }
  for (var c = 0; c < t.rollDigits; c++) {
    final digit = c < roll.length ? int.tryParse(roll[c]) : null;
    for (var d = 0; d < 10; d++) {
      bubble(t.rollBubble(c, d), d == digit ? 1.0 : null);
    }
  }

  final rnd = math.Random(seed);
  final out = Uint8List(width * height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final light = 1 - shadow * (x / width) * (y / height);
      final n = noise == 0 ? 0 : rnd.nextInt(2 * noise + 1) - noise;
      out[y * width + x] = (px[y * width + x] * light + n).round().clamp(
        0,
        255,
      );
    }
  }
  return GrayImage(width, height, out);
}

/// Rotates the page corners by [degrees] about the image centre and pulls
/// the top edge in by [keystone] (a share of its length) — a phone held
/// tilted and a little back from vertical.
List<Pt> tiltedCorners(
  int width,
  int height, {
  double degrees = 0,
  double keystone = 0,
}) {
  final base = [
    Pt(width * 0.1 + width * 0.8 * keystone / 2, height * 0.08),
    Pt(width * 0.9 - width * 0.8 * keystone / 2, height * 0.08),
    Pt(width * 0.9, height * 0.92),
    Pt(width * 0.1, height * 0.92),
  ];
  final a = degrees * math.pi / 180;
  final cx = width / 2, cy = height / 2;
  return [
    for (final p in base)
      Pt(
        cx + (p.x - cx) * math.cos(a) - (p.y - cy) * math.sin(a),
        cy + (p.x - cx) * math.sin(a) + (p.y - cy) * math.cos(a),
      ),
  ];
}
