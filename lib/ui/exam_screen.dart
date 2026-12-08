import 'package:flutter/material.dart';

import '../domain/exam.dart';
import '../domain/export.dart';
import '../domain/grading.dart';
import '../domain/marks.dart';
import '../domain/sheet_layout.dart';
import 'app_scope.dart';
import 'home_screen.dart';
import 'key_screen.dart';
import 'review_screen.dart';
import 'scan_flow.dart';
import 'share_file.dart';
import 'theme.dart';

/// One test: scan sheets, and see the rank list, the question analysis and
/// the topic analysis, all recomputed from the saved sheets on every change.
class ExamScreen extends StatefulWidget {
  const ExamScreen({required this.examId, this.openKey = false, super.key});

  final String examId;

  /// Open the key editor straight away (a test that was just created).
  final bool openKey;

  @override
  State<ExamScreen> createState() => _ExamScreenState();
}

class _ExamScreenState extends State<ExamScreen> {
  @override
  void initState() {
    super.initState();
    if (widget.openKey) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final exam = BookScope.read(context).book.examById(widget.examId);
        if (exam != null && mounted) _editKey(exam);
      });
    }
  }

  void _editKey(Exam exam) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => KeyScreen(exam: exam)));

  @override
  Widget build(BuildContext context) {
    final exam = BookScope.of(context).book.examById(widget.examId);
    if (exam == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('This test was deleted.')),
      );
    }
    final rows = rankList(exam);
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: Text(exam.name),
          actions: [
            IconButton(
              tooltip: 'Key and marking',
              icon: const Icon(Icons.key_outlined),
              onPressed: () => _editKey(exam),
            ),
            PopupMenuButton<String>(
              onSelected: (v) => _menu(v, exam),
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'ranks',
                  child: Text('Export rank list (CSV)'),
                ),
                PopupMenuItem(
                  value: 'items',
                  child: Text('Export question analysis (CSV)'),
                ),
                PopupMenuItem(value: 'delete', child: Text('Delete this test')),
              ],
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'Sheets'),
              Tab(text: 'Rank list'),
              Tab(text: 'Questions'),
              Tab(text: 'Topics'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _scan(exam),
          icon: const Icon(Icons.document_scanner_outlined),
          label: const Text('Scan a sheet'),
        ),
        body: TabBarView(
          children: [
            _SheetsTab(exam: exam, rows: rows, onOpen: (s) => _review(exam, s)),
            _RankTab(exam: exam, rows: rows, onOpen: (s) => _review(exam, s)),
            _QuestionsTab(exam: exam, rows: rows),
            _TopicsTab(exam: exam, rows: rows),
          ],
        ),
      ),
    );
  }

  Future<void> _menu(String action, Exam exam) async {
    final slug = exam.name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');
    switch (action) {
      case 'ranks':
        await shareTextFile(
          context,
          name: '$slug-rank-list.csv',
          mimeType: 'text/csv',
          content: rankListCsv(exam),
        );
      case 'items':
        await shareTextFile(
          context,
          name: '$slug-questions.csv',
          mimeType: 'text/csv',
          content: questionStatsCsv(exam),
        );
      case 'delete':
        final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Delete this test?'),
            content: Text(
              'The key and all ${exam.sheets.length} scanned results go. There is no copy '
              'anywhere else unless you exported one.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Keep'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Delete'),
              ),
            ],
          ),
        );
        if (ok != true || !mounted) return;
        final store = BookScope.read(context);
        Navigator.pop(context);
        await store.deleteExam(exam.id);
    }
  }

  Future<void> _scan(Exam exam) async {
    final reading = await scanWithCamera(context, exam);
    if (reading == null || !mounted) return;
    final result = await Navigator.of(context).push(
      MaterialPageRoute<ReviewResult>(
        builder: (_) => ReviewScreen(
          exam: exam,
          answers: [for (final a in reading.answers) a.marked],
          roll: reading.roll,
          flagged: reading.flaggedQuestions.toSet(),
          fills: [for (final a in reading.answers) a.fills],
          existingRolls: {for (final s in exam.sheets) s.roll},
        ),
      ),
    );
    if (result == null || !mounted) return;
    final store = BookScope.read(context);
    final replaced = await store.saveSheet(
      exam.id,
      ScannedSheet(
        id: store.newId('s'),
        roll: result.roll,
        name: result.name,
        answers: result.answers,
        scannedAt: DateTime.now(),
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          replaced == null
              ? 'Saved roll ${result.roll}.'
              : 'Saved roll ${result.roll}, replacing the earlier sheet.',
        ),
      ),
    );
  }

  Future<void> _review(Exam exam, ScannedSheet sheet) async {
    final store = BookScope.read(context);
    final result = await Navigator.of(context).push(
      MaterialPageRoute<ReviewResult>(
        builder: (_) => ReviewScreen(
          exam: exam,
          answers: sheet.answers,
          roll: sheet.roll,
          name: sheet.name,
          existingRolls: {
            for (final s in exam.sheets)
              if (s.id != sheet.id) s.roll,
          },
        ),
      ),
    );
    if (result == null) return;
    await store.saveSheet(
      exam.id,
      sheet.copyWith(
        roll: result.roll,
        name: result.name,
        answers: result.answers,
      ),
    );
  }
}

String _pct(double share) => '${(share * 100).toStringAsFixed(0)}%';

class _SheetsTab extends StatelessWidget {
  const _SheetsTab({
    required this.exam,
    required this.rows,
    required this.onOpen,
  });

  final Exam exam;
  final List<RankRow> rows;
  final void Function(ScannedSheet) onOpen;

  @override
  Widget build(BuildContext context) {
    final s = summarise(rows);
    final sheets = [...exam.sheets]..sort((a, b) => a.roll.compareTo(b.roll));
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${exam.template.label} · sheet ${exam.template.id}'),
                Text(keyStatus(exam)),
                Text(
                  'Marking: +${formatMarks(exam.scheme.correct)} / '
                  '−${formatMarks(exam.scheme.wrong)} · out of ${formatMarks(exam.maxMarks)}',
                ),
                if (s.count > 0) ...[
                  const SizedBox(height: 8),
                  Text(
                    '${s.count} sheets · highest ${formatMarks(s.highest)} · '
                    'median ${formatMarks(s.median)} · '
                    'lowest ${formatMarks(s.lowest)}',
                    style: text.titleSmall,
                  ),
                ],
              ],
            ),
          ),
        ),
        if (exam.keyedQuestions == 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'You can scan sheets now and set the key later; marks appear once the key is in.',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        if (sheets.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 24),
            child: Text('No sheets scanned yet. Tap "Scan a sheet".'),
          ),
        for (final sheet in sheets)
          Dismissible(
            key: ValueKey(sheet.id),
            direction: DismissDirection.endToStart,
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 16),
              color: AppTheme.wrongInk,
              child: const Icon(Icons.delete_outline, color: Colors.white),
            ),
            confirmDismiss: (_) => showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: Text('Delete roll ${sheet.roll}?'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Keep'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Delete'),
                  ),
                ],
              ),
            ),
            onDismissed: (_) =>
                BookScope.read(context).deleteSheet(exam.id, sheet.id),
            child: ListTile(
              title: Text(
                sheet.name.isEmpty
                    ? 'Roll ${sheet.roll}'
                    : '${sheet.roll} · ${sheet.name}',
              ),
              trailing: Text(
                formatMarks(grade(exam, sheet).total),
                style: text.titleMedium,
              ),
              onTap: () => onOpen(sheet),
            ),
          ),
      ],
    );
  }
}

class _RankTab extends StatelessWidget {
  const _RankTab({
    required this.exam,
    required this.rows,
    required this.onOpen,
  });

  final Exam exam;
  final List<RankRow> rows;
  final void Function(ScannedSheet) onOpen;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return const Center(child: Text('Scan sheets to see the rank list.'));
    }
    final text = Theme.of(context).textTheme;
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 96),
      itemCount: rows.length,
      itemBuilder: (context, i) {
        final r = rows[i];
        final g = r.graded;
        return ListTile(
          leading: CircleAvatar(child: Text('${r.rank}')),
          title: Text(
            g.sheet.name.isEmpty
                ? 'Roll ${g.sheet.roll}'
                : '${g.sheet.name} · ${g.sheet.roll}',
          ),
          subtitle: Text(
            '${g.count(Outcome.correct)} right · ${g.count(Outcome.wrong)} wrong · '
            '${g.count(Outcome.blank)} blank'
            '${g.count(Outcome.multiple) > 0 ? ' · ${g.count(Outcome.multiple)} double' : ''}',
          ),
          trailing: Text(
            '${formatMarks(g.total)} / ${formatMarks(exam.maxMarks)}',
            style: text.titleMedium,
          ),
          onTap: () => onOpen(g.sheet),
        );
      },
    );
  }
}

class _QuestionsTab extends StatelessWidget {
  const _QuestionsTab({required this.exam, required this.rows});

  final Exam exam;
  final List<RankRow> rows;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty || exam.keyedQuestions == 0) {
      return const Center(
        child: Text('Needs a key and at least one scanned sheet.'),
      );
    }
    final stats = questionStats(exam, rows).where((s) => s.key.counts).toList();
    final flagged = stats.where((s) => s.suspicious).length;
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        Text(
          'Correct share and how each option was chosen. Discrimination compares the '
          'top and bottom 27% of the class: near 0 or negative means the question did '
          'not separate strong from weak students.'
          '${flagged > 0 ? ' $flagged question${flagged == 1 ? '' : 's'} flagged: check the key.' : ''}',
          style: text.bodySmall,
        ),
        const SizedBox(height: 8),
        for (final s in stats)
          Card(
            color: s.suspicious
                ? AppTheme.reviewInk.withValues(alpha: 0.12)
                : null,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text('Q${s.question + 1}', style: text.titleMedium),
                      const SizedBox(width: 8),
                      Text(
                        s.key.dropped
                            ? 'dropped'
                            : 'key ${(s.key.accepted.toList()..sort()).map((o) => optionLetters[o]).join('/')}',
                      ),
                      if (s.key.topic.isNotEmpty) Text(' · ${s.key.topic}'),
                      const Spacer(),
                      if (!s.key.dropped)
                        Text(_pct(s.facility), style: text.titleMedium),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (!s.key.dropped)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: s.facility,
                        minHeight: 8,
                        color: AppTheme.correctInk,
                        semanticsLabel: '${_pct(s.facility)} correct',
                      ),
                    ),
                  const SizedBox(height: 6),
                  Text(
                    [
                      for (var o = 0; o < s.optionCounts.length; o++)
                        '${optionLetters[o]} ${s.optionCounts[o]}',
                      'blank ${s.blank}',
                      if (s.discrimination != null)
                        'D ${s.discrimination!.toStringAsFixed(2)}',
                      if (s.suspicious) 'check key',
                    ].join(' · '),
                    style: text.bodySmall,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _TopicsTab extends StatelessWidget {
  const _TopicsTab({required this.exam, required this.rows});

  final Exam exam;
  final List<RankRow> rows;

  @override
  Widget build(BuildContext context) {
    final topics = topicStats(exam, rows);
    if (rows.isEmpty || topics.isEmpty) {
      return const Center(
        child: Text('Needs a key and at least one scanned sheet.'),
      );
    }
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        if (topics.length == 1 && topics.single.topic.isEmpty)
          Text(
            'Add topic ranges on the key screen (like "1-20 Physics") to split marks by topic.',
            style: text.bodySmall,
          ),
        for (final t in topics)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          t.topic.isEmpty ? 'Untagged questions' : t.topic,
                          style: text.titleMedium,
                        ),
                      ),
                      Text(_pct(t.average), style: text.titleMedium),
                    ],
                  ),
                  Text(
                    '${t.questions} questions · class average ${_pct(t.average)} of '
                    '${formatMarks(t.maxPerStudent)} marks',
                  ),
                  const SizedBox(height: 4),
                  Text(
                    t.weakest.isEmpty
                        ? 'Nobody under 40% on this topic.'
                        : 'Under 40%: ${t.weakest.length} — rolls ${t.weakest.take(12).join(', ')}'
                              '${t.weakest.length > 12 ? '…' : ''}',
                    style: text.bodySmall,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
