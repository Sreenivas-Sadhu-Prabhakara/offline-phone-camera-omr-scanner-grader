/// A point on the printed sheet (millimetres) or in a photo (pixels).
class Pt {
  const Pt(this.x, this.y);
  final double x;
  final double y;

  @override
  String toString() => 'Pt(${x.toStringAsFixed(1)}, ${y.toStringAsFixed(1)})';
}

/// A plane-to-plane perspective map: what a camera does to a flat sheet of
/// paper. Four known points (the corner squares) pin it down exactly.
class Homography {
  Homography._(this._m);

  /// Row-major 3x3 matrix.
  final List<double> _m;

  /// The map that sends each [from] point to the matching [to] point.
  ///
  /// Throws [ArgumentError] when the points are degenerate (three in a line),
  /// which for a photo means the corner squares were misread.
  factory Homography.fromPoints(List<Pt> from, List<Pt> to) {
    if (from.length != 4 || to.length != 4) {
      throw ArgumentError('a homography needs exactly four point pairs');
    }
    // Eight unknowns h0..h7 (h8 = 1), two equations per point pair.
    final a = List.generate(8, (_) => List<double>.filled(9, 0));
    for (var i = 0; i < 4; i++) {
      final x = from[i].x, y = from[i].y, u = to[i].x, v = to[i].y;
      a[2 * i]
        ..[0] = x
        ..[1] = y
        ..[2] = 1
        ..[6] = -x * u
        ..[7] = -y * u
        ..[8] = u;
      a[2 * i + 1]
        ..[3] = x
        ..[4] = y
        ..[5] = 1
        ..[6] = -x * v
        ..[7] = -y * v
        ..[8] = v;
    }
    final h = _solve(a);
    return Homography._([...h, 1]);
  }

  /// Gaussian elimination with partial pivoting on an augmented n x (n+1)
  /// matrix.
  static List<double> _solve(List<List<double>> a) {
    final n = a.length;
    for (var col = 0; col < n; col++) {
      var pivot = col;
      for (var r = col + 1; r < n; r++) {
        if (a[r][col].abs() > a[pivot][col].abs()) pivot = r;
      }
      if (a[pivot][col].abs() < 1e-12) {
        throw ArgumentError('degenerate points: no unique perspective map');
      }
      final tmp = a[col];
      a[col] = a[pivot];
      a[pivot] = tmp;
      for (var r = 0; r < n; r++) {
        if (r == col) continue;
        final f = a[r][col] / a[col][col];
        if (f == 0) continue;
        for (var c = col; c <= n; c++) {
          a[r][c] -= f * a[col][c];
        }
      }
    }
    return [for (var i = 0; i < n; i++) a[i][n] / a[i][i]];
  }

  Pt map(Pt p) {
    final m = _m;
    final w = m[6] * p.x + m[7] * p.y + m[8];
    return Pt(
      (m[0] * p.x + m[1] * p.y + m[2]) / w,
      (m[3] * p.x + m[4] * p.y + m[5]) / w,
    );
  }

  /// The map going the other way.
  Homography inverse() {
    final m = _m;
    final a = m[0], b = m[1], c = m[2];
    final d = m[3], e = m[4], f = m[5];
    final g = m[6], h = m[7], i = m[8];
    final co = [
      e * i - f * h,
      c * h - b * i,
      b * f - c * e,
      f * g - d * i,
      a * i - c * g,
      c * d - a * f,
      d * h - e * g,
      b * g - a * h,
      a * e - b * d,
    ];
    final det = a * co[0] + b * co[3] + c * co[6];
    if (det.abs() < 1e-12) {
      throw StateError('perspective map is not invertible');
    }
    return Homography._([for (final v in co) v / det]);
  }
}
