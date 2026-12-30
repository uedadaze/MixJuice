import "editor/editor_page.dart";
// Keep compatibility with Flutter versions before the Material package split.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

void main() => runApp(const MixJuiceApp());

class MixJuiceApp extends StatelessWidget {
  const MixJuiceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: 'MixJuice',
      debugShowCheckedModeBanner: false,
      home: EditorPage(),
    );
  }
}
