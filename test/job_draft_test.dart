import 'package:flutter_test/flutter_test.dart';
import 'package:wip_board/domain/job_draft.dart';
import 'package:wip_board/domain/model.dart';

import 'fixtures.dart';

void main() {
  test('routes can be typed with lines, commas or arrows', () {
    expect(parseRoute('Cutting\n Turning \n\nQC'), [
      'Cutting',
      'Turning',
      'QC',
    ]);
    expect(parseRoute('Cut, Turn,QC'), ['Cut', 'Turn', 'QC']);
    expect(parseRoute('Cut > Turn → Heat   treat'), [
      'Cut',
      'Turn',
      'Heat treat',
    ]);
    expect(parseRoute(' , \n'), isEmpty);
  });

  const ok = JobDraft(
    number: ' j-2001 ',
    part: ' Shaft 40 ',
    quantity: '5',
    route: 'Cutting\nTurning',
  );

  test('a complete draft becomes a normalised job', () {
    expect(ok.problems(Workshop.empty), isEmpty);
    final j = ok.toJob(Workshop.empty, id: 'x', now: t0)!;
    expect(j.number, 'J-2001');
    expect(j.part, 'Shaft 40');
    expect(j.quantity, 5);
    expect(j.route, ['Cutting', 'Turning']);
    expect(j.createdAt, t0);
  });

  test('every problem is reported, in form order', () {
    const bad = JobDraft(quantity: '0');
    expect(bad.problems(Workshop.empty), [
      'Give the job a number.',
      'Say what the part is.',
      'Quantity must be a whole number from 1 up.',
      'The route needs at least one operation.',
    ]);
    expect(bad.toJob(Workshop.empty, id: 'x', now: t0), isNull);
  });

  test('job numbers must be printable and unique', () {
    final shop = Workshop(jobs: [job(number: 'J-2001')]);
    expect(ok.problems(shop), ['There is already a job J-2001.']);
    const pipe = JobDraft(number: 'J|1', part: 'p', route: 'QC');
    expect(pipe.problems(Workshop.empty).single, startsWith('Job numbers use'));
  });

  test('quantity must be a whole number', () {
    for (final q in ['', '1.5', '-2', 'ten']) {
      final d = JobDraft(number: 'J1', part: 'p', route: 'QC', quantity: q);
      expect(d.problems(Workshop.empty), hasLength(1), reason: q);
    }
  });

  test('routes are capped', () {
    final d = JobDraft(
      number: 'J1',
      part: 'p',
      route: List.generate(maxRouteSteps + 1, (i) => 'Op$i').join(','),
    );
    expect(d.problems(Workshop.empty).single, contains('at most'));
  });
}
