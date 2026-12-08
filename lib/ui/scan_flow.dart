import 'package:flutter/material.dart';

import '../data/photo_scan.dart';
import '../domain/exam.dart';
import '../domain/scanner.dart';

/// Camera or gallery, then read the photo, with a progress dialog and a plain
/// explanation if the sheet could not be read. Null when cancelled or failed.
Future<SheetReading?> scanWithCamera(BuildContext context, Exam exam) async {
  final fromCamera = await showModalBottomSheet<bool>(
    context: context,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Take a photo'),
            onTap: () => Navigator.pop(context, true),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Choose a photo'),
            onTap: () => Navigator.pop(context, false),
          ),
        ],
      ),
    ),
  );
  if (fromCamera == null || !context.mounted) return null;

  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  try {
    final bytes = await pickPhoto(fromCamera: fromCamera);
    if (bytes == null || !context.mounted) return null;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AlertDialog(
        content: Row(
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 20),
            Expanded(child: Text('Reading the sheet…')),
          ],
        ),
      ),
    );
    final (SheetReading?, String?) result;
    try {
      result = await scanPhotoBytes(bytes, exam.templateId);
    } finally {
      navigator.pop();
    }
    final (reading, error) = result;
    if (reading == null) {
      if (context.mounted) {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Could not read that photo'),
            content: Text(error ?? 'Unknown problem.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
      return null;
    }
    if (reading.contrast < 60) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'The photo is dim. Check the highlighted answers carefully.',
          ),
        ),
      );
    }
    return reading;
  } on Exception catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text('Camera or photo problem: $e')),
    );
    return null;
  }
}
