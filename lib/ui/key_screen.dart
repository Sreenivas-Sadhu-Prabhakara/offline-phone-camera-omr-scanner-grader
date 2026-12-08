import 'package:flutter/material.dart';

import '../domain/exam.dart';
import '../domain/key_text.dart';
import '../domain/marks.dart';
import 'app_scope.dart';
import 'review_screen.dart';
import 'scan_flow.dart';

/// The test's name, marking scheme, answer key and topics.
class KeyScreen extends StatefulWidget {
  const KeyScreen({required this.exam, super.key});

  final Exam exam;

  @override
  State<KeyScreen> createState() => _KeyScreenState();
}

class _KeyScreenState extends State<KeyScreen> {
  late final Exam e = widget.exam;
  late final _name = TextEditingController(text: e.name);
  late final _correct = TextEditingController(
    text: formatMarks(e.scheme.correct),
  );
  late final _wrong = TextEditingController(text: formatMarks(e.scheme.wrong));
  late final _blank = TextEditingController(text: formatMarks(e.scheme.blank));
  late final _key = TextEditingController(
    text: e.keyedQuestions == 0 ? '' : keyToText(e.key),
  );
  late final _topics = TextEditingController(text: topicsToText(e.key));
  late bool _multipleIsWrong = e.scheme.multipleIsWrong;

  @override
  void dispose() {
    for (final c in [_name, _correct, _wrong, _blank, _key, _topics]) {
      c.dispose();
    }
    super.dispose();
  }

  int get _questions => e.template.questions;

  @override
  Widget build(BuildContext context) {
    final correct = parseMarks(_correct.text);
    final wrong = parseMarks(_wrong.text);
    final blank = parseMarks(_blank.text);
    final keyParse = parseKeyText(
      _key.text,
      questions: _questions,
      options: e.template.options,
    );
    final (topics, topicErrors) = parseTopicText(
      _topics.text,
      questions: _questions,
    );
    final keyed = keyParse.items.values.where((k) => k.counts).length;
    final valid =
        correct != null &&
        correct > 0 &&
        wrong != null &&
        wrong >= 0 &&
        blank != null &&
        blank >= 0 &&
        keyParse.ok &&
        topicErrors.isEmpty;

    String? marksError(String text, int? v, {bool positive = false}) {
      if (v == null) return 'Like 4, 0.25 or 1/3';
      if (positive ? v <= 0 : v < 0) {
        return positive ? 'Above 0' : 'Write it without a minus';
      }
      return null;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Key and marking')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Test name'),
          ),
          const SizedBox(height: 16),
          Text(
            'Marking scheme',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (label, c, v, pos) in [
                ('Correct +', _correct, correct, true),
                ('Wrong −', _wrong, wrong, false),
                ('Blank −', _blank, blank, false),
              ]) ...[
                Expanded(
                  child: TextField(
                    controller: c,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: label,
                      errorText: marksError(c.text, v, positive: pos),
                      errorMaxLines: 2,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _multipleIsWrong,
            onChanged: (v) => setState(() => _multipleIsWrong = v),
            title: const Text('Two or more bubbles counts as wrong'),
            subtitle: Text(
              _multipleIsWrong
                  ? 'Loses the wrong-answer marks'
                  : 'Treated as blank',
            ),
          ),
          const Text(
            'Use the scheme your exam announces. Common ones: +4 / −1, +1 / −0.25, '
            '+1 / 0. Fractions like 1/3 are kept exactly.',
          ),
          const Divider(height: 32),
          Text('Answer key', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          TextField(
            controller: _key,
            minLines: 3,
            maxLines: 8,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              hintText: 'ABCDA BCDDA …  or  1A 2C 3B …',
              helperText:
                  '(AB) accepts either · * drops a question (marks to all) · '
                  '- leaves it out. $keyed of $_questions questions keyed.',
              helperMaxLines: 3,
              errorText: keyParse.ok
                  ? null
                  : keyParse.errors.take(3).join('\n'),
              errorMaxLines: 4,
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _scanKeySheet,
            icon: const Icon(Icons.photo_camera_outlined),
            label: const Text('Scan a sheet filled in as the key'),
          ),
          const Divider(height: 32),
          Text(
            'Topics (optional)',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _topics,
            minLines: 2,
            maxLines: 8,
            decoration: InputDecoration(
              hintText: '1-20 Physics\n21-40 Chemistry',
              helperText:
                  'One range per line. Gives per-topic marks and weak-topic lists.',
              errorText: topicErrors.isEmpty
                  ? null
                  : topicErrors.take(3).join('\n'),
              errorMaxLines: 4,
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 80),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton(
            onPressed: valid
                ? () async {
                    final key = [
                      for (var q = 0; q < _questions; q++)
                        (keyParse.items[q] ?? const KeyItem()).copyWith(
                          topic: topics[q] ?? '',
                        ),
                    ];
                    await BookScope.read(context).updateExam(
                      e.copyWith(
                        name: _name.text.trim().isEmpty
                            ? e.name
                            : _name.text.trim(),
                        key: key,
                        scheme: Scheme(
                          correct: correct,
                          wrong: wrong,
                          blank: blank,
                          multipleIsWrong: _multipleIsWrong,
                        ),
                      ),
                    );
                    if (context.mounted) Navigator.pop(context);
                  }
                : null,
            child: const Text('Save key'),
          ),
        ),
      ),
    );
  }

  Future<void> _scanKeySheet() async {
    final reading = await scanWithCamera(context, e);
    if (reading == null || !mounted) return;
    final result = await Navigator.of(context).push(
      MaterialPageRoute<ReviewResult>(
        builder: (_) => ReviewScreen(
          exam: e,
          answers: [for (final a in reading.answers) a.marked],
          flagged: reading.flaggedQuestions.toSet(),
          fills: [for (final a in reading.answers) a.fills],
          keyMode: true,
        ),
      ),
    );
    if (result == null) return;
    final key = [
      for (final a in result.answers)
        a.isEmpty ? const KeyItem() : KeyItem(accepted: a.toSet()),
    ];
    setState(() => _key.text = keyToText(key));
  }
}
