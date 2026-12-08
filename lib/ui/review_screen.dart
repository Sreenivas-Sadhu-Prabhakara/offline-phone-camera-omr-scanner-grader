import 'package:flutter/material.dart';

import '../domain/exam.dart';
import '../domain/sheet_layout.dart';
import 'theme.dart';

/// What the teacher confirmed on the review screen.
class ReviewResult {
  const ReviewResult(this.roll, this.name, this.answers);
  final String roll;
  final String name;
  final List<List<int>> answers;
}

/// Shows what was read from a sheet, lets the teacher correct any bubble,
/// and saves only when they press Save. Rows the scanner was unsure about
/// (light marks, erasures, two bubbles) are highlighted with their fill
/// levels.
///
/// With [keyMode] it reads a teacher's filled-in sheet as the answer key, so
/// there is no roll number or name.
class ReviewScreen extends StatefulWidget {
  const ReviewScreen({
    required this.exam,
    required this.answers,
    this.roll = '',
    this.name = '',
    this.flagged = const {},
    this.fills,
    this.keyMode = false,
    this.existingRolls = const {},
    super.key,
  });

  final Exam exam;
  final List<List<int>> answers;
  final String roll;
  final String name;
  final Set<int> flagged;
  final List<List<double>>? fills;
  final bool keyMode;

  /// Roll numbers already saved for this test (other than this sheet), to warn
  /// before a re-scan replaces one.
  final Set<String> existingRolls;

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  late final TextEditingController _roll = TextEditingController(
    text: widget.roll,
  );
  late final TextEditingController _name = TextEditingController(
    text: widget.name,
  );
  late final List<List<int>> _answers = [
    for (final a in widget.answers) [...a],
  ];

  @override
  void dispose() {
    _roll.dispose();
    _name.dispose();
    super.dispose();
  }

  String? get _rollProblem {
    final r = _roll.text.trim();
    if (r.isEmpty) return 'Enter the roll number.';
    if (r.contains('?')) {
      return 'Some roll digits were blank or double-marked. Type the roll number.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.exam.template;
    final rollProblem = widget.keyMode ? null : _rollProblem;
    final replaces =
        !widget.keyMode && widget.existingRolls.contains(_roll.text.trim());
    final multi = [
      for (var q = 0; q < _answers.length; q++)
        if (_answers[q].length > 1) q,
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.keyMode ? 'Check the key sheet' : 'Check this sheet',
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!widget.keyMode)
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _roll,
                          decoration: InputDecoration(
                            labelText: 'Roll number',
                            errorText: rollProblem,
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _name,
                          decoration: const InputDecoration(
                            labelText: 'Name (optional)',
                          ),
                        ),
                      ),
                    ],
                  ),
                if (replaces)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Roll ${_roll.text.trim()} already has a sheet in this test. Saving replaces it.',
                      style: const TextStyle(color: AppTheme.reviewInk),
                    ),
                  ),
                const SizedBox(height: 8),
                Text(
                  widget.flagged.isEmpty
                      ? 'Tap a bubble to change it. Nothing is saved until you press Save.'
                      : '${widget.flagged.length} highlighted question${widget.flagged.length == 1 ? '' : 's'} '
                            'need a look. Tap a bubble to change it. Nothing is saved until you press Save.',
                ),
                if (multi.isNotEmpty)
                  Text(
                    'Two or more bubbles on: ${multi.map((q) => q + 1).join(', ')}',
                    style: const TextStyle(color: AppTheme.reviewInk),
                  ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: _answers.length,
              itemBuilder: (context, q) => _row(context, t, q),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Discard'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: rollProblem != null
                      ? null
                      : () => Navigator.pop(
                          context,
                          ReviewResult(
                            _roll.text.trim(),
                            _name.text.trim(),
                            _answers,
                          ),
                        ),
                  child: Text(widget.keyMode ? 'Use as key' : 'Save'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, SheetTemplate t, int q) {
    final flagged = widget.flagged.contains(q);
    final key = widget.keyMode ? null : widget.exam.key[q];
    final marked = _answers[q];
    Widget? verdict;
    if (key != null && key.counts) {
      final right =
          key.dropped ||
          (marked.length == 1 && key.accepted.contains(marked.single));
      verdict = Icon(
        right ? Icons.check : (marked.isEmpty ? Icons.remove : Icons.close),
        color: right
            ? AppTheme.correctInk
            : (marked.isEmpty ? null : AppTheme.wrongInk),
        semanticLabel: right ? 'correct' : (marked.isEmpty ? 'blank' : 'wrong'),
      );
    }
    final fills = widget.fills;
    return Container(
      color: flagged ? AppTheme.reviewInk.withValues(alpha: 0.14) : null,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            child: Text(
              '${q + 1}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          for (var o = 0; o < t.options; o++)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: _Bubble(
                letter: optionLetters[o],
                filled: marked.contains(o),
                onTap: () => setState(() {
                  if (marked.contains(o)) {
                    marked.remove(o);
                  } else {
                    marked
                      ..add(o)
                      ..sort();
                  }
                }),
              ),
            ),
          const SizedBox(width: 4),
          ?verdict,
          if (flagged && fills != null && q < fills.length)
            Expanded(
              child: Text(
                fills[q].map((f) => '${(f * 100).round()}').join(' · '),
                textAlign: TextAlign.end,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.letter,
    required this.filled,
    required this.onTap,
  });

  final String letter;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: filled,
      label: 'Option $letter',
      child: InkResponse(
        onTap: onTap,
        radius: 26,
        child: Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: filled ? scheme.primary : null,
            border: Border.all(color: scheme.outline, width: 1.5),
          ),
          child: Text(
            letter,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: filled ? scheme.onPrimary : scheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}
