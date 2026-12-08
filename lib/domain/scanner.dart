import 'dart:math' as math;
import 'dart:typed_data';

import 'geometry.dart';
import 'gray_image.dart';
import 'sheet_layout.dart';

/// Why a photo could not be read. The message is shown to the teacher as is.
class ScanException implements Exception {
  const ScanException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// How dark a bubble has to be. Fill is 0 for clean paper and 1 for the
/// blackness of the corner squares.
class ScanSettings {
  const ScanSettings({this.markedAt = 0.35, this.faintAt = 0.15});

  /// At or above this a bubble counts as filled.
  final double markedAt;

  /// Between this and [markedAt] a bubble is "faint": not counted, but the
  /// question is flagged for the teacher to look at (an erasure, a light tick).
  final double faintAt;
}

/// What the scanner saw for one question (or one roll-number column).
class BubbleRow {
  const BubbleRow(this.fills, this.marked, this.needsReview);

  /// Fill of each bubble, 0..1, in printed order.
  final List<double> fills;

  /// Indices of the bubbles counted as filled.
  final List<int> marked;

  /// True when something on this row is borderline and a person should check.
  final bool needsReview;
}

class SheetReading {
  const SheetReading({
    required this.answers,
    required this.rollColumns,
    required this.corners,
    required this.contrast,
  });

  final List<BubbleRow> answers;
  final List<BubbleRow> rollColumns;

  /// Where the corner squares were found in the (downsampled) photo, in the
  /// order top-left, top-right, bottom-right, bottom-left of the sheet.
  final List<Pt> corners;

  /// Paper minus ink brightness, 0..255. Low values mean a dim or washed-out
  /// photo.
  final double contrast;

  /// The roll number, with `?` for any column that is blank or double-marked.
  String get roll => rollColumns
      .map((c) => c.marked.length == 1 ? '${c.marked.single}' : '?')
      .join();

  bool get rollNeedsReview => rollColumns.any((c) => c.marked.length != 1);

  List<int> get flaggedQuestions => [
    for (var i = 0; i < answers.length; i++)
      if (answers[i].needsReview || answers[i].marked.length > 1) i,
  ];
}

/// Photos are reduced to this many pixels on the longer side before reading.
const int scanMaxSide = 1600;

/// Reads a photographed sheet of [template].
///
/// Steps: shrink the photo; mark pixels darker than their surroundings; find
/// the four solid corner squares among the dark blobs; fit the perspective
/// map from sheet millimetres to photo pixels; then measure every bubble
/// against the paper right around it, so a shadow across half the sheet does
/// not turn blank bubbles into answers.
SheetReading readSheet(
  GrayImage photo,
  SheetTemplate template, {
  ScanSettings settings = const ScanSettings(),
}) {
  final img = photo.downsample(scanMaxSide);
  if (img.width < 200 || img.height < 200) {
    throw const ScanException('The photo is too small to read.');
  }
  final blobs = _darkBlobs(img);
  final quad = _cornerQuad(img, blobs);
  if (quad == null) {
    throw const ScanException(
      'Could not find the four black corner squares. Fit the whole sheet in '
      'the frame, on a plain surface, with all four squares visible.',
    );
  }
  final oriented = _orient(img, template, quad);
  if (oriented == null) {
    throw ScanException(
      'Found four squares but no bubbles where sheet ${template.id} has them. '
      'Is this the right sheet design, printed at actual size?',
    );
  }
  final (corners, toPhoto) = oriented;

  // The ink reference: the middle of each corner square.
  var black = 0.0;
  for (final c in corners) {
    black += _discMean(img, c, 2);
  }
  black /= 4;

  final reader = _BubbleReader(img, toPhoto, black, settings);
  final answers = [
    for (var q = 0; q < template.questions; q++)
      reader.row([
        for (var o = 0; o < template.options; o++) template.answerBubble(q, o),
      ]),
  ];
  final rolls = [
    for (var c = 0; c < template.rollDigits; c++)
      reader.row([for (var d = 0; d < 10; d++) template.rollBubble(c, d)]),
  ];
  return SheetReading(
    answers: answers,
    rollColumns: rolls,
    corners: corners,
    contrast: reader.meanPaper - black,
  );
}

class _BubbleReader {
  _BubbleReader(this.img, this.h, this.black, this.settings);

  final GrayImage img;
  final Homography h;
  final double black;
  final ScanSettings settings;
  double _paperSum = 0;
  int _paperCount = 0;

  double get meanPaper => _paperCount == 0 ? 255 : _paperSum / _paperCount;

  static const double r = SheetTemplate.bubbleRadius;

  double _at(Pt sheet) {
    final p = h.map(sheet);
    return img.sample(p.x, p.y);
  }

  /// Mean brightness well inside the printed ring.
  double _inner(Pt c) {
    var sum = _at(c);
    var n = 1;
    for (final rr in const [0.22, 0.42, 0.6]) {
      for (var k = 0; k < 8; k++) {
        final a = k * math.pi / 4 + rr;
        sum += _at(Pt(c.x + rr * r * math.cos(a), c.y + rr * r * math.sin(a)));
        n++;
      }
    }
    return sum / n;
  }

  /// Paper just outside the ring. The median ignores a stray stroke from a
  /// neighbouring answer or a printed number.
  double _paper(Pt c) {
    final v = <double>[
      for (var k = 0; k < 16; k++)
        _at(
          Pt(
            c.x + (r + 1.0) * math.cos(k * math.pi / 8),
            c.y + (r + 1.0) * math.sin(k * math.pi / 8),
          ),
        ),
    ]..sort();
    return (v[7] + v[8]) / 2;
  }

  double fill(Pt c) {
    final paper = _paper(c);
    _paperSum += paper;
    _paperCount++;
    final range = paper - black;
    if (range < 10) return 1; // no paper visible around it: treat as ink
    return ((paper - _inner(c)) / range).clamp(0.0, 1.0);
  }

  BubbleRow row(List<Pt> bubbles) {
    final fills = [for (final b in bubbles) fill(b)];
    final marked = [
      for (var i = 0; i < fills.length; i++)
        if (fills[i] >= settings.markedAt) i,
    ];
    final faint = fills.any(
      (f) => f >= settings.faintAt && f < settings.markedAt,
    );
    return BubbleRow(fills, marked, faint);
  }
}

double _discMean(GrayImage img, Pt c, double radius) {
  var sum = 0.0;
  var n = 0;
  for (var dy = -radius; dy <= radius; dy++) {
    for (var dx = -radius; dx <= radius; dx++) {
      sum += img.sample(c.x + dx, c.y + dy);
      n++;
    }
  }
  return sum / n;
}

class _Blob {
  _Blob(
    this.area,
    this.minX,
    this.minY,
    this.maxX,
    this.maxY,
    this.cx,
    this.cy,
  );
  final int area;
  final int minX, minY, maxX, maxY;
  final double cx, cy;
  int get w => maxX - minX + 1;
  int get h => maxY - minY + 1;
}

/// Pixels clearly darker than the average of a window around them (an
/// eighth of the photo across), grouped into connected blobs. Blobs touching
/// the photo's edge are dropped: that is the table, not the sheet.
List<_Blob> _darkBlobs(GrayImage img) {
  final w = img.width, h = img.height;
  final integral = Int64List((w + 1) * (h + 1));
  for (var y = 0; y < h; y++) {
    var rowSum = 0;
    for (var x = 0; x < w; x++) {
      rowSum += img.pixels[y * w + x];
      integral[(y + 1) * (w + 1) + x + 1] =
          integral[y * (w + 1) + x + 1] + rowSum;
    }
  }
  final half = math.max(w, h) ~/ 16;
  final dark = Uint8List(w * h);
  for (var y = 0; y < h; y++) {
    final y0 = math.max(0, y - half), y1 = math.min(h, y + half + 1);
    for (var x = 0; x < w; x++) {
      final x0 = math.max(0, x - half), x1 = math.min(w, x + half + 1);
      final sum =
          integral[y1 * (w + 1) + x1] -
          integral[y0 * (w + 1) + x1] -
          integral[y1 * (w + 1) + x0] +
          integral[y0 * (w + 1) + x0];
      final count = (y1 - y0) * (x1 - x0);
      // dark when below 75% of the local mean
      if (img.pixels[y * w + x] * count * 4 < sum * 3) dark[y * w + x] = 1;
    }
  }

  final blobs = <_Blob>[];
  final stack = Int32List(w * h);
  for (var start = 0; start < w * h; start++) {
    if (dark[start] != 1) continue;
    var top = 0;
    stack[top++] = start;
    dark[start] = 2;
    var area = 0, sx = 0, sy = 0;
    var minX = w, minY = h, maxX = 0, maxY = 0;
    while (top > 0) {
      final p = stack[--top];
      final x = p % w, y = p ~/ w;
      area++;
      sx += x;
      sy += y;
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
      if (x > 0 && dark[p - 1] == 1) {
        dark[p - 1] = 2;
        stack[top++] = p - 1;
      }
      if (x < w - 1 && dark[p + 1] == 1) {
        dark[p + 1] = 2;
        stack[top++] = p + 1;
      }
      if (y > 0 && dark[p - w] == 1) {
        dark[p - w] = 2;
        stack[top++] = p - w;
      }
      if (y < h - 1 && dark[p + w] == 1) {
        dark[p + w] = 2;
        stack[top++] = p + w;
      }
    }
    final touchesEdge =
        minX == 0 || minY == 0 || maxX == w - 1 || maxY == h - 1;
    if (!touchesEdge) {
      blobs.add(_Blob(area, minX, minY, maxX, maxY, sx / area, sy / area));
    }
  }
  return blobs;
}

double _cross(Pt o, Pt a, Pt b) =>
    (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x);

double _dist(Pt a, Pt b) =>
    math.sqrt(math.pow(a.x - b.x, 2) + math.pow(a.y - b.y, 2));

/// The four corner squares, in cyclic (clockwise on screen) order but with
/// the starting corner still unknown.
///
/// Candidates are solid, roughly square blobs. Of every four of the largest
/// candidates that look like a sheet's corners — similar sizes, a convex
/// four-sided shape about as long as an A4 page — the one enclosing the
/// biggest area wins, because the corner squares sit outside everything
/// else printed or filled in.
List<Pt>? _cornerQuad(GrayImage img, List<_Blob> blobs) {
  final minArea = img.width * img.height * 0.00006;
  final candidates = blobs.where((b) {
    if (b.area < minArea) return false;
    final longSide = math.max(b.w, b.h), shortSide = math.min(b.w, b.h);
    if (longSide > shortSide * 2) return false;
    return b.area >= 0.45 * b.w * b.h;
  }).toList()..sort((a, b) => b.area.compareTo(a.area));
  final top = candidates.take(12).toList();

  List<Pt>? best;
  var bestArea = 0.0;
  final n = top.length;
  for (var a = 0; a < n; a++) {
    for (var b = a + 1; b < n; b++) {
      for (var c = b + 1; c < n; c++) {
        for (var d = c + 1; d < n; d++) {
          final group = [top[a], top[b], top[c], top[d]];
          final areas = group.map((g) => g.area).toList()..sort();
          if (areas.last > areas.first * 3) continue;
          final pts = _cyclic([for (final g in group) Pt(g.cx, g.cy)]);
          if (pts == null) continue;
          final s = [
            for (var i = 0; i < 4; i++) _dist(pts[i], pts[(i + 1) % 4]),
          ];
          if (s[0] > s[2] * 2 || s[2] > s[0] * 2) continue;
          if (s[1] > s[3] * 2 || s[3] > s[1] * 2) continue;
          final ratio = (s[0] + s[2]) / (s[1] + s[3]);
          final aspect = ratio > 1 ? ratio : 1 / ratio;
          if (aspect < 1.1 || aspect > 2.2) continue;
          final area =
              (_cross(pts[0], pts[1], pts[2]).abs() +
                  _cross(pts[0], pts[2], pts[3]).abs()) /
              2;
          // A corner square is small next to the sheet; a big blob is not one.
          if (areas.last * 40 > area) continue;
          if (area > bestArea) {
            bestArea = area;
            best = pts;
          }
        }
      }
    }
  }
  return best;
}

/// Orders four points around their centre; null unless they form a convex
/// quadrilateral.
List<Pt>? _cyclic(List<Pt> pts) {
  final cx = pts.fold(0.0, (s, p) => s + p.x) / 4;
  final cy = pts.fold(0.0, (s, p) => s + p.y) / 4;
  final sorted = [...pts]
    ..sort(
      (a, b) => math
          .atan2(a.y - cy, a.x - cx)
          .compareTo(math.atan2(b.y - cy, b.x - cx)),
    );
  double? sign;
  for (var i = 0; i < 4; i++) {
    final c = _cross(sorted[i], sorted[(i + 1) % 4], sorted[(i + 2) % 4]);
    if (c.abs() < 1e-6) return null;
    sign ??= c.sign;
    if (c.sign != sign) return null;
  }
  return sorted;
}

/// Decides which found square is the sheet's top-left, by trying all four
/// rotations and keeping the one where the printed bubble rings show up
/// where the template says they are. This is what lets a sheet be photographed
/// sideways or upside down.
(List<Pt>, Homography)? _orient(GrayImage img, SheetTemplate t, List<Pt> quad) {
  final probes = <Pt>[
    for (var q = 0; q < t.questions; q += math.max(1, t.questions ~/ 30))
      t.answerBubble(q, q % t.options),
    for (var c = 0; c < t.rollDigits; c++) t.rollBubble(c, (c * 3) % 10),
  ];
  (List<Pt>, Homography)? best;
  var bestScore = 0.0;
  for (var rot = 0; rot < 4; rot++) {
    final corners = [for (var i = 0; i < 4; i++) quad[(i + rot) % 4]];
    final Homography h;
    try {
      h = Homography.fromPoints(SheetTemplate.markers, corners);
    } on ArgumentError {
      continue;
    }
    final score = _ringContrast(img, h, probes);
    if (score > bestScore) {
      bestScore = score;
      best = (corners, h);
    }
  }
  // Rings are thin; a real sheet still shows a clear step from paper to ring.
  return bestScore >= 8 ? best : null;
}

double _ringContrast(GrayImage img, Homography h, List<Pt> probes) {
  const r = SheetTemplate.bubbleRadius;
  double ring(Pt c, double radius) {
    var s = 0.0;
    for (var k = 0; k < 16; k++) {
      final p = h.map(
        Pt(
          c.x + radius * math.cos(k * math.pi / 8),
          c.y + radius * math.sin(k * math.pi / 8),
        ),
      );
      s += img.sample(p.x, p.y);
    }
    return s / 16;
  }

  var total = 0.0;
  for (final c in probes) {
    final darkest = [
      ring(c, r - 0.35),
      ring(c, r),
      ring(c, r + 0.35),
    ].reduce(math.min);
    total += ring(c, r + 1.1) - darkest;
  }
  return total / probes.length;
}
