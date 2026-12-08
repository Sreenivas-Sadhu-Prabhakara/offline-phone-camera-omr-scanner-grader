import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:omr_grader/data/photo_scan.dart';
import 'package:omr_grader/domain/geometry.dart';
import 'package:omr_grader/domain/gray_image.dart';
import 'package:omr_grader/domain/scanner.dart';
import 'package:omr_grader/domain/sheet_layout.dart';

import 'support/render_sheet.dart';

/// A fixed answer pattern that uses every option and leaves some blank.
Map<int, List<int>> pattern(SheetTemplate t, {Set<int> blanks = const {}}) => {
  for (var q = 0; q < t.questions; q++)
    if (!blanks.contains(q)) q: [(q * 7 + q ~/ 3) % t.options],
};

void expectReads(SheetReading r, SheetTemplate t, Map<int, List<int>> answers) {
  for (var q = 0; q < t.questions; q++) {
    expect(
      r.answers[q].marked,
      answers[q] ?? const <int>[],
      reason: 'question ${q + 1}',
    );
  }
}

void main() {
  final abcd50 = SheetTemplate.byId('abcd-50')!;

  test('every template fits inside the corner squares', () {
    for (final t in SheetTemplate.all) {
      expect(
        t.rightmostInk,
        lessThan(SheetTemplate.markers[1].x - 6),
        reason: t.id,
      );
      expect(
        t.lowestInk,
        lessThan(SheetTemplate.markers[2].y - 6),
        reason: t.id,
      );
      expect(
        t.columns * SheetTemplate.maxRowsPerColumn,
        greaterThanOrEqualTo(t.questions),
      );
    }
  });

  test('homography maps the four points and inverts', () {
    const from = [Pt(0, 0), Pt(10, 0), Pt(10, 20), Pt(0, 20)];
    const to = [Pt(5, 7), Pt(110, 12), Pt(120, 230), Pt(-3, 210)];
    final h = Homography.fromPoints(from, to);
    for (var i = 0; i < 4; i++) {
      final p = h.map(from[i]);
      expect(p.x, closeTo(to[i].x, 1e-6));
      expect(p.y, closeTo(to[i].y, 1e-6));
    }
    final back = h.inverse().map(h.map(const Pt(3.3, 14.1)));
    expect(back.x, closeTo(3.3, 1e-6));
    expect(back.y, closeTo(14.1, 1e-6));
    expect(
      () => Homography.fromPoints(from, const [
        Pt(0, 0),
        Pt(1, 1),
        Pt(2, 2),
        Pt(3, 3),
      ]),
      throwsArgumentError,
    );
  });

  test('reads a straight, evenly lit sheet', () {
    final answers = pattern(abcd50, blanks: {4, 17, 33});
    final img = renderSheet(abcd50, answers: answers, roll: '204517');
    final r = readSheet(img, abcd50);
    expectReads(r, abcd50, answers);
    expect(r.roll, '204517');
    expect(r.rollNeedsReview, isFalse);
    expect(r.flaggedQuestions, isEmpty);
    expect(r.contrast, greaterThan(150));
  });

  test('reads a tilted, keystoned sheet under a shadow, with noise', () {
    const w = 1200, h = 1600;
    final answers = pattern(abcd50, blanks: {0, 49});
    final img = renderSheet(
      abcd50,
      answers: answers,
      roll: '990001',
      pageCorners: tiltedCorners(w, h, degrees: 7, keystone: 0.12),
      shadow: 0.45,
      noise: 12,
    );
    final r = readSheet(img, abcd50);
    expectReads(r, abcd50, answers);
    expect(r.roll, '990001');
  });

  test('reads a sheet photographed upside down', () {
    final answers = pattern(abcd50);
    final img = renderSheet(
      abcd50,
      answers: answers,
      roll: '123456',
      pageCorners: tiltedCorners(1200, 1600, degrees: 180),
    );
    final r = readSheet(img, abcd50);
    expectReads(r, abcd50, answers);
    expect(r.roll, '123456');
  });

  test('reads a sheet photographed sideways', () {
    final t = SheetTemplate.byId('abcd-20')!;
    final answers = pattern(t);
    // Landscape photo, sheet rotated a quarter turn.
    const w = 1600, h = 1200;
    final img = renderSheet(
      t,
      answers: answers,
      roll: '000777',
      width: w,
      height: h,
      pageCorners: const [
        Pt(1500, 120),
        Pt(1500, 1080),
        Pt(140, 1080),
        Pt(140, 120),
      ],
    );
    final r = readSheet(img, t);
    expectReads(r, t, answers);
    expect(r.roll, '000777');
  });

  test('reads every template, including 100 questions and five options', () {
    for (final t in SheetTemplate.all) {
      final answers = pattern(t, blanks: {1});
      final r = readSheet(renderSheet(t, answers: answers, roll: '314159'), t);
      expectReads(r, t, answers);
      expect(r.roll, '314159', reason: t.id);
    }
  });

  test('two filled bubbles are both reported and flagged', () {
    final answers = {
      ...pattern(abcd50),
      9: [0, 2],
    };
    final r = readSheet(
      renderSheet(abcd50, answers: answers, roll: '111111'),
      abcd50,
    );
    expect(r.answers[9].marked, [0, 2]);
    expect(r.flaggedQuestions, [9]);
  });

  test('a light, half-pressed mark is not counted but is flagged', () {
    final answers = pattern(abcd50);
    final r = readSheet(
      renderSheet(abcd50, answers: answers, roll: '111111', faint: {12: 0.3}),
      abcd50,
    );
    expect(r.answers[12].marked, isEmpty);
    expect(r.answers[12].needsReview, isTrue);
    expect(r.flaggedQuestions, contains(12));
    expect(r.answers[13].marked, answers[13]);
  });

  test('a small but dark pencil fill still counts', () {
    final answers = pattern(abcd50);
    final r = readSheet(
      renderSheet(abcd50, answers: answers, roll: '222222', fillRadius: 0.7),
      abcd50,
    );
    expectReads(r, abcd50, answers);
  });

  test('a missing or double roll digit shows as ? and asks for review', () {
    final r = readSheet(
      renderSheet(abcd50, answers: pattern(abcd50), roll: '12x456'),
      abcd50,
    );
    expect(r.roll, '12?456');
    expect(r.rollNeedsReview, isTrue);
  });

  test('a photo with no sheet in it is refused with a reason', () {
    final blank = GrayImage.filled(800, 1000, 200);
    expect(
      () => readSheet(blank, abcd50),
      throwsA(
        isA<ScanException>().having(
          (e) => e.message,
          'message',
          contains('corner squares'),
        ),
      ),
    );
  });

  test('downsample keeps proportions and averages', () {
    final img = GrayImage.filled(3200, 2000, 100);
    final small = img.downsample(1600);
    expect(small.width, 1600);
    expect(small.height, 1000);
    expect(small.at(5, 5), 100);
  });

  test('a JPEG straight from a camera decodes and reads', () {
    final answers = pattern(abcd50);
    final render = renderSheet(
      abcd50,
      answers: answers,
      roll: '555123',
      noise: 6,
    );
    final photo = img.Image(width: render.width, height: render.height);
    for (var y = 0; y < render.height; y++) {
      for (var x = 0; x < render.width; x++) {
        final v = render.at(x, y);
        // A warm indoor tint: the decoder must still find the grey.
        photo.setPixelRgb(
          x,
          y,
          (v * 1.0).round(),
          (v * 0.93).round(),
          (v * 0.8).round(),
        );
      }
    }
    final gray = decodeGray(img.encodeJpg(photo, quality: 75))!;
    final r = readSheet(gray, abcd50);
    expectReads(r, abcd50, answers);
    expect(r.roll, '555123');
    expect(decodeGray(Uint8List.fromList([1, 2, 3])), isNull);
  });
}
