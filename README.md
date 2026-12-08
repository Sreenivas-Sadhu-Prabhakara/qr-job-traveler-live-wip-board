# QR Job Traveler & Live WIP Board — for multi-operation job shops

Once the route card leaves the office, work-in-progress is invisible: the owner spends the
day answering "where is my part?", and parts stall between operations without anyone
noticing. This app prints a QR on the traveler (route card), operators scan it at the start
and end of each operation, and a live board shows every open job, the operation it is at,
and how long it has been sitting idle.

Explainer site: **[sreenivas-sadhu-prabhakara.github.io/qr-job-traveler-live-wip-board](https://sreenivas-sadhu-prabhakara.github.io/qr-job-traveler-live-wip-board/)** ·
part of [Open MSME](https://sreenivas-sadhu-prabhakara.github.io/openmsme/) (MSME-003).

## What it does

- **Printable QR traveler.** For each job, an SVG page with the job details, a QR for the
  job, one QR per operation on its route, and blank start / finish / initials boxes so the
  card still works on paper. Any phone or PC browser opens and prints it. Long routes make
  the page taller, never the codes smaller.
- **Scan at start and end.** Phone camera, a USB or Bluetooth "keyboard wedge" barcode
  scanner, or typing the job number — all three go through the same checks.
- **Scan rules that hold** (`lib/domain/scan_rules.dart`):
  1. a finished job takes no more scans;
  2. the job QR means "the next step": finish the running operation, or start the next;
  3. an operation QR starts that operation if it is next, or finishes it if it is running;
  4. one operation at a time, in route order — the owner (not the operator) may skip an
     operation a job does not need;
  5. a finish within 20 seconds of the start is refused as a double read of the same card.

  A refused scan writes nothing and says why in a sentence the operator can act on.
- **Live WIP board.** Every open job with its current operation, running or idle, and for
  how long. Jobs idle past the stall threshold (60 minutes by default, editable) are marked
  **stalled** and sorted first. A per-operation strip shows how many jobs are running at,
  and queued for, each operation. Refreshes every 30 seconds.
- **Work vs waiting.** For each job, lead time split exactly into work (start to finish of
  each operation) and waiting (everything else: queueing before the first operation and
  between operations).
- **Undo, not edit.** The scan log is the source of truth; positions are recomputed from it
  every time. A wrong scan is fixed by removing the job's latest scan.
- **Manual export.** Scan log CSV and a per-job summary CSV (state, current operation, lead,
  work, wait and idle minutes). Cells starting with `= + - @` are prefixed so a spreadsheet
  does not run them as formulas.
- **Offline, private, no account.** No sign-up, no server, no analytics; the app's own code
  makes no network calls (a test enforces this).

## Who it's for

Small machine shops and fabrication job shops in India and the Philippines where a part
hops across cutting, turning, milling, heat treatment, QC and dispatch, and where the owner
— not an ERP — keeps track of where everything is.

## The rules it implements

No statute or regulation governs this tool (the catalog lists none). The rules it
implements are shop-floor conventions and the QR standard:

| Rule | Where | What the app does |
| --- | --- | --- |
| Traveler / route card | `domain/traveler_svg.dart` | One card per job, operations numbered in route order, a QR per operation, paper fallback boxes |
| QR code, ISO/IEC 18004 | `qr` package, `domain/traveler_svg.dart` | Encoded with error-correction level M and the four-module quiet zone the standard requires |
| Payload format `WIP1` | `domain/payload.dart` | `WIP1\|<job>` and `WIP1\|<job>\|<op>`; anything else is refused, so a payment QR or another system's label is never taken for a job |
| Route order | `domain/scan_rules.dart` | Start only the next open operation; one running at a time |
| Idle / stalled | `domain/progress.dart`, `domain/board.dart` | Idle = time since the job last moved while nothing runs; stalled = idle **longer than** the threshold |
| Lead = work + waiting | `domain/progress.dart` | Clock time; skipped operations count zero work |

## Install and run

Flutter 3.44 or newer with Dart 3.12.

```sh
flutter pub get
flutter run                 # on a connected phone or emulator

flutter test                # scan rules, board, traveler, export, the docs' worked example
flutter analyze
dart format --output=none --set-exit-if-changed .

flutter build apk --release # Android
flutter build ios --release # iOS, on a Mac with Xcode
```

The app asks for the camera the first time the scan screen opens. Refuse it, or run on a
device with no camera, and the text field below still takes typed or USB-scanned codes.

### Data

One JSON document on the device under the key `wipboard.workshop.v1`, via
`shared_preferences`. Jobs, settings and the scan log; nothing else, nowhere else. A
corrupt document opens as an empty workshop and the unreadable text is kept under a side
key instead of being overwritten.

### Code layout

```
lib/
  domain/   pure Dart: payload, scan rules, progress, board, traveler SVG, export (unit-tested)
  data/     the JSON store on the phone, and the store the screens talk to
  ui/       board, scan, job, new job, settings
test/       unit tests per domain rule, a store test, widget tests of the scan flow
docs/       the explainer site published with GitHub Pages
```

`lib/domain/` imports no Flutter and no plugins — a test enforces it.

### Dependencies, and why each one is here

| Dependency | Why |
| --- | --- |
| `mobile_scanner` | Camera QR reading. On Android it uses Google ML Kit barcode scanning (the bundled model, so nothing is downloaded at first use); on iOS, Apple's Vision framework. |
| `qr` | Pure-Dart QR encoder (no Flutter, no platform code) used for both the printed traveler and the on-screen QR. |
| `shared_preferences` | The smallest well-known local store on both platforms. |
| `share_plus` | Opens the system share sheet to hand a traveler or a CSV to the owner's own apps. |
| `flutter_lints` | Lint rules, development only. |

## Scope and accuracy — what it does NOT do

- **No sync between phones.** The board lives on the phone that records the scans. It is
  "live" for whoever holds that phone — one central scan phone, or the owner's phone with a
  USB scanner. Several phones scanning separately each see only their own scans. There is
  **no automatic backup**; the CSV export is the backup.
- **Clock time, not shift time.** A part waiting overnight shows the night as idle. No
  shifts, holidays or machine calendars.
- **One pass per operation.** No rework loops, split lots, partial quantities per
  operation, or parallel operations on one job.
- **No scheduling, capacity planning, costing, or due-date tracking.**
- **It records what is scanned.** It cannot tell whether an operator scanned at the right
  moment; the numbers are only as good as the habit.
- **Third-party scanner library.** The app's own code makes no network calls and requests
  no internet permission, but the Android ML Kit library bundled by `mobile_scanner` may add
  entries to the merged Android manifest and is governed by Google's ML Kit terms. If that
  matters for your shop, check the merged manifest of your build, or use the USB-scanner /
  typed path, which needs no camera at all.
- **Printing is through the browser.** The traveler is an SVG page; there is no direct
  printer or label-printer support.
- **Design choices made without a user to ask:** the 20-second double-scan guard, the
  60-minute default stall threshold, the five-step default route (Cutting, Turning,
  Milling, QC, Dispatch), and the rule that only the owner screen can skip an operation.
  The threshold and route are editable in Settings; the guard is a constant in
  `lib/domain/scan_rules.dart`.
- **English-only interface.**
- **Verified by:** `flutter analyze`, `flutter test` (unit + widget tests), and decoding the
  printed traveler's QR codes with macOS's built-in QR detector. Not yet run on a physical
  phone camera.

MIT licensed.
