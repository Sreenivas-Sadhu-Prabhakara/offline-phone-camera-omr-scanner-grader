import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:omr_grader/data/book_repository.dart';
import 'package:omr_grader/data/book_store.dart';
import 'package:omr_grader/domain/exam.dart';
import 'package:omr_grader/main.dart';
import 'package:omr_grader/ui/review_screen.dart';

/// The real widget tree over a book held in memory (no storage plugin).
Future<BookStore> pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(420, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final store = BookStore(BookRepository.unavailable());
  await tester.pumpWidget(OmrApp(store: store));
  await tester.pumpAndSettle();
  return store;
}

void main() {
  testWidgets('create a test, type its key, and see results', (tester) async {
    final store = await pumpApp(tester);
    expect(find.text('No tests yet'), findsOneWidget);

    await tester.tap(find.text('New test'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Weekly 12');
    await tester.tap(find.text('20 questions · ABCD'));
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    // A new test opens straight onto its key.
    expect(find.text('Key and marking'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(4), 'ABCDQ');
    await tester.pumpAndSettle();
    expect(find.textContaining('"Q" is not one of ABCD'), findsOneWidget);
    final save = find.widgetWithText(FilledButton, 'Save key');
    expect(tester.widget<FilledButton>(save).onPressed, isNull);

    await tester.enterText(find.byType(TextField).at(4), 'ABCDA');
    await tester.enterText(find.byType(TextField).at(2), '1'); // wrong −1
    await tester.enterText(find.byType(TextField).at(1), '4'); // correct +4
    await tester.pumpAndSettle();
    expect(find.textContaining('5 of 20 questions keyed'), findsOneWidget);
    await tester.tap(save);
    await tester.pumpAndSettle();

    final exam = store.book.exams.single;
    expect(exam.keyedQuestions, 5);
    expect(exam.scheme.correct, 1200);
    expect(exam.scheme.wrong, 300);
    expect(find.text('5 of 20 questions keyed'), findsOneWidget);

    // Two sheets as the scanner would hand them over after review.
    List<List<int>> answers(String s) => [
      for (final ch in s.padRight(20, '.').split(''))
        ch == '.' ? <int>[] : ['ABCD'.indexOf(ch)],
    ];
    await store.saveSheet(
      exam.id,
      ScannedSheet(
        id: 'a',
        roll: '000101',
        answers: answers('ABCDA'),
        scannedAt: DateTime(2026),
      ),
    );
    await store.saveSheet(
      exam.id,
      ScannedSheet(
        id: 'b',
        roll: '000102',
        answers: answers('ABDD.'),
        scannedAt: DateTime(2026),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('highest 20'), findsOneWidget);
    await tester.tap(find.text('Rank list'));
    await tester.pumpAndSettle();
    expect(find.text('Roll 000101'), findsOneWidget);
    expect(find.text('20 / 20'), findsOneWidget);
    expect(find.text('11 / 20'), findsOneWidget);
  });

  testWidgets('a sheet with an unreadable roll cannot be saved until fixed', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final exam = Exam(
      id: 'x',
      name: 'T',
      templateId: 'abcd-20',
      createdAt: DateTime(2026),
    );
    ReviewResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await Navigator.of(context).push(
                MaterialPageRoute<ReviewResult>(
                  builder: (_) => ReviewScreen(
                    exam: exam,
                    answers: List.generate(
                      20,
                      (q) => q == 3 ? [0, 2] : [q % 4],
                    ),
                    roll: '12?456',
                    flagged: const {3},
                    fills: List.generate(20, (_) => [0.9, 0.0, 0.5, 0.0]),
                    existingRolls: const {'123456'},
                  ),
                ),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Some roll digits were blank'), findsOneWidget);
    expect(find.textContaining('Two or more bubbles on: 4'), findsOneWidget);
    final save = find.widgetWithText(FilledButton, 'Save');
    expect(tester.widget<FilledButton>(save).onPressed, isNull);

    await tester.enterText(find.byType(TextField).first, '123456');
    await tester.pumpAndSettle();
    expect(find.textContaining('Saving replaces it'), findsOneWidget);

    // Clear the stray C on question 4.
    await tester.tap(find.text('C').at(3));
    await tester.pumpAndSettle();
    expect(find.textContaining('Two or more bubbles'), findsNothing);

    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(result?.roll, '123456');
    expect(result?.answers[3], [0]);
  });

  testWidgets('sheets page lists every printable design and the limits', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Printable sheets and help'));
    await tester.pumpAndSettle();
    expect(find.text('100 questions · ABCD'), findsOneWidget);
    expect(find.text('50 questions · ABCDE'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('no cloud and no sync'),
      300,
    );
    expect(find.text('What this app does not do'), findsOneWidget);
    expect(find.textContaining('no cloud and no sync'), findsOneWidget);
  });
}
