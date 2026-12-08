import 'package:flutter/material.dart';

import '../domain/exam.dart';
import '../domain/sheet_layout.dart';
import 'app_scope.dart';
import 'exam_screen.dart';
import 'sheets_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = BookScope.of(context);
    final exams = store.book.exams;
    return Scaffold(
      appBar: AppBar(
        title: const Text('OMR Grader'),
        actions: [
          IconButton(
            tooltip: 'Printable sheets and help',
            icon: const Icon(Icons.description_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SheetsScreen()),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _newTest(context),
        icon: const Icon(Icons.add),
        label: const Text('New test'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          if (store.saveError != null)
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  '${store.saveError} Export your results before closing the app.',
                ),
              ),
            ),
          if (exams.isEmpty) ...[
            const SizedBox(height: 48),
            Text(
              'No tests yet',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            const Text(
              'Print a sheet from the sheets page, create a test, enter its answer key, '
              'then scan each student\'s sheet with the camera. Everything stays on this phone.',
            ),
          ],
          for (final e in exams)
            Card(
              child: ListTile(
                title: Text(e.name),
                subtitle: Text(
                  '${e.template.label} · ${e.sheets.length} sheet${e.sheets.length == 1 ? '' : 's'}'
                  '${e.keyedQuestions == 0 ? ' · no key yet' : ''}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ExamScreen(examId: e.id),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _newTest(BuildContext context) async {
    final result = await showDialog<(String, String)>(
      context: context,
      builder: (_) => const _NewTestDialog(),
    );
    if (result == null || !context.mounted) return;
    final exam = await BookScope.read(context).createExam(result.$1, result.$2);
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ExamScreen(examId: exam.id, openKey: true),
      ),
    );
  }
}

class _NewTestDialog extends StatefulWidget {
  const _NewTestDialog();

  @override
  State<_NewTestDialog> createState() => _NewTestDialogState();
}

class _NewTestDialogState extends State<_NewTestDialog> {
  final _name = TextEditingController();
  String _template = SheetTemplate.all[1].id;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New test'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _name,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Test name',
              hintText: 'Weekly test 12',
            ),
          ),
          const SizedBox(height: 16),
          const Text('Printed on sheet'),
          RadioGroup<String>(
            groupValue: _template,
            onChanged: (v) => setState(() => _template = v ?? _template),
            child: Column(
              children: [
                for (final t in SheetTemplate.all)
                  RadioListTile<String>(
                    value: t.id,
                    title: Text(t.label),
                    subtitle: Text('sheet ${t.id}'),
                    contentPadding: EdgeInsets.zero,
                  ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, (_name.text, _template)),
          child: const Text('Create'),
        ),
      ],
    );
  }
}

/// Short label for an exam's key state, shared by screens.
String keyStatus(Exam e) => e.keyedQuestions == 0
    ? 'No answer key yet'
    : '${e.keyedQuestions} of ${e.template.questions} questions keyed';
