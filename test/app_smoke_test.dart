import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wip_board/data/workshop_repository.dart';
import 'package:wip_board/data/workshop_store.dart';
import 'package:wip_board/main.dart';

import 'fixtures.dart';

/// The real widget tree over a workshop held in memory, with a clock the
/// test moves. Scans go through the typed / USB-scanner field, which is the
/// same path a camera read takes.
void main() {
  late DateTime clock;

  Future<WorkshopStore> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    clock = t0;
    final store = WorkshopStore(
      WorkshopRepository.unavailable(),
      clock: () => clock,
    );
    await tester.pumpWidget(WipBoardApp(store: store, useCamera: false));
    await tester.pumpAndSettle();
    return store;
  }

  testWidgets('an empty floor invites the first job', (tester) async {
    await pumpApp(tester);
    expect(find.text('WIP Board'), findsOneWidget);
    expect(find.text('No jobs on the floor'), findsOneWidget);
    expect(find.text('Create a job'), findsOneWidget);
  });

  testWidgets('create a job, scan it, and the board shows where it is', (
    tester,
  ) async {
    final store = await pumpApp(tester);

    await tester.tap(find.text('Create a job'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'j-1042');
    await tester.enterText(fields.at(1), 'Flange 80');
    await tester.enterText(fields.at(4), 'Cutting\nTurning\nQC');
    await tester.pumpAndSettle();
    expect(find.textContaining('3 operations'), findsOneWidget);
    await tester.ensureVisible(find.text('Create job'));
    await tester.tap(find.text('Create job'));
    await tester.pumpAndSettle();

    // Straight to the job page, with its traveler QR.
    expect(find.text('J-1042'), findsOneWidget);
    expect(find.textContaining('Waiting for Cutting'), findsOneWidget);
    expect(find.bySemanticsLabel('QR code for WIP1|J-1042'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Waiting for Cutting (not started)'), findsOneWidget);

    // An operator scans the operation-1 QR on the traveler.
    await tester.tap(find.text('Scan'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), 'WIP1|J-1042|1');
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pumpAndSettle();
    expect(find.text('Started Cutting on J-1042'), findsOneWidget);

    // A second read of the same card right away is refused.
    await tester.enterText(find.byType(TextField).at(1), 'WIP1|J-1042|1');
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pumpAndSettle();
    expect(find.textContaining('Scanned twice?'), findsOneWidget);

    clock = at(25);
    await tester.enterText(find.byType(TextField).at(1), 'WIP1|J-1042|1');
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pumpAndSettle();
    expect(find.text('Finished Cutting on J-1042'), findsOneWidget);
    expect(store.shop.events, hasLength(2));

    // Two hours later nobody has started turning: the board flags it.
    clock = at(25 + 120);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Waiting for Turning · Cutting done'), findsOneWidget);
    expect(find.text('STALLED · idle 2h 00m'), findsOneWidget);
    expect(find.text('Turning: 0 running · 1 waiting'), findsOneWidget);
  });

  testWidgets('an unknown job is refused and writes nothing', (tester) async {
    final store = await pumpApp(tester);
    await tester.tap(find.text('Scan'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), 'J-1');
    await tester.tap(find.text('Record'));
    await tester.pumpAndSettle();
    expect(find.text('No job J-1 on this phone.'), findsOneWidget);
    expect(find.text('Undo this scan'), findsNothing);
    expect(store.shop.events, isEmpty);
  });
}
