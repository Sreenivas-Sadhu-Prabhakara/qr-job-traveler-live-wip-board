import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/workshop_repository.dart';
import 'data/workshop_store.dart';
import 'ui/app_scope.dart';
import 'ui/board_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // If the phone will not give the app its own storage, the board still opens
  // and still works for the session; it says it cannot keep anything.
  WorkshopRepository repository;
  try {
    repository = WorkshopRepository(await SharedPreferences.getInstance());
  } on Exception {
    repository = WorkshopRepository.unavailable();
  }

  runApp(WipBoardApp(store: WorkshopStore(repository)));
}

class WipBoardApp extends StatefulWidget {
  const WipBoardApp({required this.store, this.useCamera = true, super.key});

  final WorkshopStore store;

  /// Off in widget tests, which have no camera; scanning then goes through
  /// the typed / USB-scanner field, the same path a camera scan takes.
  final bool useCamera;

  @override
  State<WipBoardApp> createState() => _WipBoardAppState();
}

class _WipBoardAppState extends State<WipBoardApp> {
  @override
  void dispose() {
    widget.store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return WorkshopScope(
      notifier: widget.store,
      child: MaterialApp(
        title: 'WIP Board',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        home: BoardScreen(useCamera: widget.useCamera),
      ),
    );
  }
}
