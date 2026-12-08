# Offline phone-camera OMR scanner and grader

Photograph a filled bubble sheet with an ordinary phone, check what was read, and the
marks, the rank list and the per-question and per-topic analysis are ready on the spot —
no dedicated scanner, no per-sheet service, no internet. Flutter app for Android and iOS.

Explainer site and printable sheets: **https://sreenivas-sadhu-prabhakara.github.io/offline-phone-camera-omr-scanner-grader/** ·
part of [Open MSME](https://sreenivas-sadhu-prabhakara.github.io/openmsme/), open-source
tools for micro and small businesses in India and the Philippines.

## What it does

- **Prints its own sheets.** A4 sheets with four solid corner squares, a 6-digit roll-number
  grid and 20, 50 or 100 questions (A–D) or 50 questions (A–E). Shared from the app as SVG,
  and in [`docs/sheets/`](docs/sheets/). The same layout code draws the sheet and tells the
  scanner where to look.
- **Reads a photo of a filled sheet, fully offline.** Finds the four corner squares, fits the
  perspective map from the page to the photo, and measures each bubble against the paper
  just around it, so shadows, keystoning, sideways and upside-down photos still read.
- **Never saves a reading by itself.** The review screen shows the roll number and every
  answer; light marks, erasures, double marks and unreadable roll digits are highlighted with
  their fill levels, and any bubble can be corrected before Save. Re-scanning a roll number
  replaces the earlier sheet, with a warning.
- **Grades against your key and scheme.** Key typed in order (`ABCDA BCDDA`) or numbered
  (`1A 2C 3B`), or scanned from a sheet the teacher fills in. `(AB)` accepts either answer,
  `*` drops a question (marks to everyone), `-` leaves a question out. Positive, negative and
  blank marks, fractions kept exactly, double marks as wrong or as blank.
- **Rank list** with shared ranks for ties (1, 2, 2, 4), right/wrong/blank counts, highest,
  median and lowest.
- **Question analysis:** share correct, option counts, discrimination index, and a
  "check key" flag.
- **Topic analysis:** class average per topic from ranges like `1-20 Physics`, and the
  students under 40% in each topic.
- **CSV export** of the rank list (with per-topic marks and every response) and of the
  question analysis, through the phone's share sheet.

## Who it's for

Coaching centres, review centres and schools that run weekly multiple-choice tests on paper
and today grade them by hand, through a per-sheet service, or on a single dedicated scanner —
in India and the Philippines.

## The rules it implements

No law or regulator governs how a private test is graded, so there is no regulation to cite.
These are the grading and analysis rules the app implements, all in `lib/domain/`:

| Rule | What the app does | Where |
| --- | --- | --- |
| Marking scheme | +correct, −wrong, −blank per question, as entered by the teacher. Marks kept as integers of 1/300 mark, so 0.25, ⅓, ½ add up exactly. | `marks.dart`, `grading.dart` |
| Double marks | Two or more filled bubbles: graded as wrong (default) or as blank. | `grading.dart` |
| Either-answer / dropped questions | Any accepted option earns the marks; a dropped question gives everyone the marks. | `exam.dart`, `grading.dart` |
| Ranking | Standard competition ranking: equal totals share a rank and the next rank is skipped. | `grading.dart` |
| Item facility | Share of students who answered correctly. | `grading.dart` |
| Item discrimination | Upper-27% minus lower-27% share correct (Kelley's 27% groups), from 4 students up. | `grading.dart` |
| Key check | Flagged when discrimination is negative or a wrong option out-draws the keyed one. | `grading.dart` |
| Topic weakness | Students scoring under 40% of a topic's marks. | `grading.dart` |
| Filled / faint | Fill ≥ 0.35 (0 = paper, 1 = the corner squares' black) counts; 0.15–0.35 is flagged for review. | `scanner.dart` |

Use the marking scheme your exam announces; the app does not encode any exam body's rules.

## Install and run

Flutter 3.44 or newer.

```sh
flutter pub get
flutter run                      # on a connected phone or emulator
flutter test                     # scanner, grading, analysis, export, widgets
flutter analyze
flutter build apk --release      # Android
flutter build ios --release      # iOS, on a Mac with Xcode
dart run tool/make_sheets.dart   # regenerate docs/sheets/*.svg from the layout
```

Layout: `lib/domain/` is pure Dart (no Flutter, no I/O — a test enforces it), `lib/data/` is
storage and photo decoding, `lib/ui/` is the screens. The scanner tests render synthetic
photos of filled sheets (tilted, keystoned, shadowed, noisy, sideways, upside down, light
pencil, double marks, JPEG-compressed) and read them back through the real pipeline.

Dependencies, each for something the app cannot do itself: `image_picker` (the phone's
camera app and gallery), `image` (decode JPEG/PNG in pure Dart), `shared_preferences`
(keep tests on the phone), `share_plus` (hand exports and sheets to the share sheet).

## Scope and accuracy

- **Reads only its own sheets**, printed at actual size. It cannot read another company's OMR
  design, and a sheet printed "fit to page" puts the bubbles in the wrong place.
- **One photo per sheet**, taken with the phone's camera app; there is no live viewfinder
  or batch auto-capture.
- **Bubbles, not handwriting.** The written name and roll boxes are for people. A name can be
  typed on the review screen.
- **Rules, not a trained model.** The thresholds were tuned on synthetic and rendered test
  photos, not on a large corpus of real student sheets. Crumpled or curled sheets, a covered
  corner square, or a very dim photo can be misread or refused — every reading is shown for
  checking before it is saved.
- The sheet design is chosen when the test is created; scanning a different design with it
  is not reliably detected (the review screen will show nonsense answers).
- **No cloud, no sync, no backup.** Results live on one phone; export the CSVs to keep a copy.
  Two phones cannot scan into the same test. Photos are not kept.
- No outbound network calls, no account, no analytics. The Android manifest declares no
  permissions, not even internet.
- A grading aid, not an official examination system.

## Licence

MIT. See [LICENSE](LICENSE).
