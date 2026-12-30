import "editor/editor_page.dart";
// Keep compatibility with Flutter versions before the Material package split.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'package:path_provider/path_provider.dart';
import 'presets/storage.dart';
import 'presets/design.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Storage? storage;
  Library initial = const Library();
  try {
    storage = Storage(await getApplicationSupportDirectory());
    initial = storage.load();
  } catch (_) {
    storage = null;
  }
  runApp(MixJuiceApp(storage: storage, initial: initial));
}

class MixJuiceApp extends StatelessWidget {
  final Storage? storage;
  final Library initial;
  const MixJuiceApp({super.key, this.storage, this.initial = const Library()});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MixJuice',
      debugShowCheckedModeBanner: false,
      home: EditorPage(storage: storage, initial: initial),
    );
  }
}
