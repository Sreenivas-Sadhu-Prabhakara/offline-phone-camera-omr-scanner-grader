import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import '../domain/gray_image.dart';
import '../domain/scanner.dart';
import '../domain/sheet_layout.dart';

/// Turns any photo file (JPEG, PNG, HEIC is decoded by the picker) into the
/// greyscale picture the scanner reads, upright per the camera's EXIF tag.
GrayImage? decodeGray(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  final upright = img.bakeOrientation(decoded);
  final rgb = upright
      .convert(numChannels: 3, format: img.Format.uint8)
      .getBytes(order: img.ChannelOrder.rgb);
  final w = upright.width, h = upright.height;
  final gray = Uint8List(w * h);
  for (var i = 0, j = 0; i < gray.length; i++, j += 3) {
    gray[i] = (rgb[j] * 299 + rgb[j + 1] * 587 + rgb[j + 2] * 114) ~/ 1000;
  }
  return GrayImage(w, h, gray);
}

/// Decodes and reads a photo on a background isolate so the screen does not
/// freeze. Returns the reading, or a message saying why it failed.
Future<(SheetReading?, String?)> scanPhotoBytes(
  Uint8List bytes,
  String templateId,
) {
  return Isolate.run(() {
    final template = SheetTemplate.byId(templateId);
    if (template == null) return (null, 'Unknown sheet design $templateId.');
    try {
      final gray = decodeGray(bytes);
      if (gray == null) {
        return (null, 'That file is not a photo this app can open.');
      }
      return (readSheet(gray, template), null);
    } on ScanException catch (e) {
      return (null, e.message);
    } on Object {
      // A damaged or unusual image file: say so rather than crash the screen.
      return (null, 'That photo could not be decoded. Take it again.');
    }
  });
}

/// Asks the phone's own camera app (or gallery) for one photo. The picture
/// stays on the phone; nothing is uploaded.
Future<Uint8List?> pickPhoto({required bool fromCamera}) async {
  final file = await ImagePicker().pickImage(
    source: fromCamera ? ImageSource.camera : ImageSource.gallery,
    maxWidth: 2400,
    maxHeight: 2400,
    imageQuality: 92,
    requestFullMetadata: false,
  );
  return file?.readAsBytes();
}
