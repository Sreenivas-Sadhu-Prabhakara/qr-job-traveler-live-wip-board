/// Checking a new job before it goes on the floor.
library;

import 'model.dart';

/// The longest route a single traveler prints.
const int maxRouteSteps = 30;

/// Reads a route typed as one operation per line or separated by commas or
/// `>` / `→` arrows, e.g. `Cutting > Turning > QC`.
List<String> parseRoute(String text) => text
    .split(RegExp(r'[\n,>→]'))
    .map((s) => s.trim().replaceAll(RegExp(r'\s+'), ' '))
    .where((s) => s.isNotEmpty)
    .toList();

/// What the owner typed into the new-job form.
class JobDraft {
  const JobDraft({
    this.number = '',
    this.part = '',
    this.customer = '',
    this.quantity = '1',
    this.route = '',
    this.note = '',
  });

  final String number;
  final String part;
  final String customer;
  final String quantity;
  final String route;
  final String note;

  /// Every problem that blocks saving, in the order of the form. Empty means
  /// the job can be created.
  List<String> problems(Workshop shop) {
    final out = <String>[];
    final n = normaliseJobNumber(number);
    if (n.isEmpty) {
      out.add('Give the job a number.');
    } else if (!jobNumberPattern.hasMatch(n)) {
      out.add(
        'Job numbers use letters, digits, space, - . _ / and at most 24 '
        'characters, starting with a letter or digit.',
      );
    } else if (shop.jobByNumber(n) != null) {
      out.add('There is already a job $n.');
    }
    if (part.trim().isEmpty) out.add('Say what the part is.');
    final q = int.tryParse(quantity.trim());
    if (q == null || q < 1 || q > 1000000) {
      out.add('Quantity must be a whole number from 1 up.');
    }
    final steps = parseRoute(route);
    if (steps.isEmpty) {
      out.add('The route needs at least one operation.');
    } else if (steps.length > maxRouteSteps) {
      out.add('A route can have at most $maxRouteSteps operations.');
    }
    return out;
  }

  /// The job, if [problems] is empty; otherwise null.
  Job? toJob(Workshop shop, {required String id, required DateTime now}) {
    if (problems(shop).isNotEmpty) return null;
    return Job(
      id: id,
      number: normaliseJobNumber(number),
      part: part.trim(),
      customer: customer.trim(),
      quantity: int.parse(quantity.trim()),
      route: List.unmodifiable(parseRoute(route)),
      createdAt: now,
      note: note.trim(),
    );
  }
}
