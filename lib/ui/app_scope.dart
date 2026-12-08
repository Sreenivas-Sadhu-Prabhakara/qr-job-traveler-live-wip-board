import 'package:flutter/widgets.dart';

import '../data/workshop_store.dart';

/// Hands the workshop down the widget tree and rebuilds screens when it
/// changes. One [InheritedNotifier] instead of a state-management package:
/// the app has exactly one piece of shared state.
class WorkshopScope extends InheritedNotifier<WorkshopStore> {
  const WorkshopScope({
    required WorkshopStore super.notifier,
    required super.child,
    super.key,
  });

  static WorkshopStore of(BuildContext context) {
    final store = context
        .dependOnInheritedWidgetOfExactType<WorkshopScope>()
        ?.notifier;
    assert(store != null, 'No WorkshopScope above this widget');
    return store!;
  }

  /// For callbacks that only need to act, not rebuild.
  static WorkshopStore read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<WorkshopScope>();
    assert(scope?.notifier != null, 'No WorkshopScope above this widget');
    return scope!.notifier!;
  }
}
