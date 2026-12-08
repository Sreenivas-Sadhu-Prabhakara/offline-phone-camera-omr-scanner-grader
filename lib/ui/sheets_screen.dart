import 'package:flutter/material.dart';

import '../domain/sheet_layout.dart';
import '../domain/sheet_svg.dart';
import 'share_file.dart';

/// The printable sheets, how to print and photograph them, and what the app
/// does not do.
class SheetsScreen extends StatelessWidget {
  const SheetsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Sheets and help')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Printable sheets', style: text.titleLarge),
          const SizedBox(height: 8),
          const Text(
            'Each sheet is an A4 SVG file. Print it at 100% / actual size, not "fit to '
            'page", in black. Photocopies are fine as long as the four black corner '
            'squares stay solid and the copy is not shrunk.',
          ),
          const SizedBox(height: 8),
          for (final t in SheetTemplate.all)
            Card(
              child: ListTile(
                title: Text(t.label),
                subtitle: Text(
                  'sheet ${t.id} · ${t.rollDigits}-digit roll number',
                ),
                trailing: const Icon(Icons.share_outlined),
                onTap: () => shareTextFile(
                  context,
                  name: 'omr-sheet-${t.id}.svg',
                  mimeType: 'image/svg+xml',
                  content: sheetSvg(t),
                ),
              ),
            ),
          const SizedBox(height: 16),
          Text('Taking a good photo', style: text.titleLarge),
          const SizedBox(height: 8),
          const Text(
            '• Lay the sheet flat on a darker, plain surface.\n'
            '• Hold the phone above it so all four corner squares are in the frame.\n'
            '• Avoid a hard shadow of the phone across the bubbles.\n'
            '• Sideways or upside-down photos are fine; the app turns them.\n'
            '• Every reading is shown for checking before it is saved. Light marks, '
            'erasures and double marks are highlighted.',
          ),
          const SizedBox(height: 16),
          Text('What this app does not do', style: text.titleLarge),
          const SizedBox(height: 8),
          const Text(
            'It reads only the sheets printed from this page; it cannot read another '
            'company\'s OMR sheet design. It has no account, no cloud and no sync: '
            'tests and results live on this phone only, so export the CSV files to keep '
            'a copy. It does not read handwriting — the written roll number and name '
            'are for people; the app reads the roll-number bubbles. It never sends a '
            'result to a student or parent by itself.',
          ),
        ],
      ),
    );
  }
}
