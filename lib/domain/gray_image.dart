import 'dart:typed_data';

/// An 8-bit greyscale picture: 0 is black ink, 255 is white paper.
///
/// The scanner works on this and nothing else, so the whole of the reading
/// logic runs (and is tested) without a camera, a decoder or a device.
class GrayImage {
  GrayImage(this.width, this.height, this.pixels)
    : assert(pixels.length == width * height, 'pixel count mismatch');

  /// A blank image filled with one value.
  factory GrayImage.filled(int width, int height, int value) {
    final data = Uint8List(width * height)..fillRange(0, width * height, value);
    return GrayImage(width, height, data);
  }

  final int width;
  final int height;
  final Uint8List pixels;

  int at(int x, int y) => pixels[y * width + x];

  /// Bilinear sample at a fractional position. Outside the picture counts as
  /// black, so a bubble that falls off the edge can never read as "blank".
  double sample(double x, double y) {
    if (x < 0 || y < 0 || x > width - 1 || y > height - 1) return 0;
    final x0 = x.floor();
    final y0 = y.floor();
    final x1 = x0 + 1 < width ? x0 + 1 : x0;
    final y1 = y0 + 1 < height ? y0 + 1 : y0;
    final fx = x - x0;
    final fy = y - y0;
    final top = at(x0, y0) * (1 - fx) + at(x1, y0) * fx;
    final bottom = at(x0, y1) * (1 - fx) + at(x1, y1) * fx;
    return top * (1 - fy) + bottom * fy;
  }

  /// Shrinks by whole-pixel box averaging until the longer side is at most
  /// [maxSide]. A 12-megapixel photo carries far more detail than a 5 mm
  /// bubble needs and would only make the scan slow.
  GrayImage downsample(int maxSide) {
    final longer = width > height ? width : height;
    if (longer <= maxSide) return this;
    final factor = (longer / maxSide).ceil();
    final w = width ~/ factor;
    final h = height ~/ factor;
    final out = Uint8List(w * h);
    final area = factor * factor;
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        var sum = 0;
        for (var dy = 0; dy < factor; dy++) {
          final row = (y * factor + dy) * width + x * factor;
          for (var dx = 0; dx < factor; dx++) {
            sum += pixels[row + dx];
          }
        }
        out[y * w + x] = sum ~/ area;
      }
    }
    return GrayImage(w, h, out);
  }
}
