import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

/// Hands a text file to the phone's share sheet (save to Files, Drive, email
/// to yourself, a printer app). The app itself sends nothing anywhere.
Future<void> shareTextFile(
  BuildContext context, {
  required String name,
  required String mimeType,
  required String content,
}) async {
  try {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(utf8.encode(content), mimeType: mimeType)],
        fileNameOverrides: [name],
        subject: name,
      ),
    );
  } on Exception catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Could not share: $e')));
  }
}
