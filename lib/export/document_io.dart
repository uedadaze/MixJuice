import 'dart:convert';
import 'package:flutter/services.dart';

class DocumentIO {
  const DocumentIO();
  static const channel = MethodChannel('mixjuice/documents');
  Future<Uint8List?> read() => channel.invokeMethod<Uint8List>('read');
  Future<bool> save(String name, String text) async =>
      await channel.invokeMethod<bool>(
          'save', {'name': name, 'bytes': utf8.encode(text)}) ??
      false;
  Future<void> copy(String text) =>
      Clipboard.setData(ClipboardData(text: text));
  Future<String> paste() async =>
      (await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '';
}
