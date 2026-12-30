import 'dart:convert';
import 'dart:io';
import 'design.dart';

class Storage {
  final File file;
  Storage(Directory dir) : file = File('${dir.path}/mixjuice.json');
  File get backup => File('${file.path}.bak');
  String? warning;
  bool blocked = false;

  Library read(File f, {bool archive = false}) {
    final Json j = jsonDecode(utf8.decode(f.readAsBytesSync()));
    if (j['schemaVersion'] is int && j['schemaVersion'] > 2) {
      throw UnsupportedError('schemaVersion');
    }
    final value = Library.parse(j);
    if (archive && j["schemaVersion"] == 1) protectLegacy(f);
    return value;
  }

  File get legacy => File('${file.path}.v1');
  void protectLegacy(File source) {
    if (legacy.existsSync()) {
      if (legacy.readAsStringSync() != source.readAsStringSync()) {
        throw StateError('v1 backup differs');
      }
      return;
    }
    final staged = source.copySync('${legacy.path}.tmp');
    read(staged);
    staged.renameSync(legacy.path);
  }

  Library load() {
    try {
      if (file.existsSync()) return read(file);
      if (!backup.existsSync() &&
          !legacy.existsSync() &&
          !File('${file.path}.blocked').existsSync()) {
        return const Library();
      }
    } on UnsupportedError {
      blocked = true;
      warning = '新しい形式のため保存できません。原本を保持しています';
      return const Library();
    } on FileSystemException {
      blocked = true;
      warning = '読み込みに失敗しました。保存できません';
      return const Library();
    } catch (_) {
      try {
        File('${file.path}.blocked').createSync();
        file.renameSync(
            '${file.path}.broken-${DateTime.now().microsecondsSinceEpoch}');
      } on FileSystemException {
        blocked = true;
        warning = '退避できないため保存を停止しました';
        return const Library();
      }
    }
    try {
      late Library restored;
      try {
        restored = read(backup, archive: true);
      } on UnsupportedError {
        rethrow;
      } catch (_) {
        restored = read(legacy);
      }

      write(restored);
      warning = 'バックアップから復元しました';
      return restored;
    } catch (_) {
      blocked = true;
      warning = '復旧できません。現在は一時編集のみ可能です';
      return const Library();
    }
  }

  // A synchronous transaction cannot be overtaken by a timer or another save.
  void write(Library value) {
    if (blocked) throw StateError('read only');
    final temp = File('${file.path}.tmp');
    temp.writeAsStringSync(jsonEncode(value.toJson()), flush: true);
    read(temp);
    if (file.existsSync()) {
      read(file, archive: true);
      final copy = file.copySync('${backup.path}.tmp');
      read(copy);
      copy.renameSync(backup.path);
    }
    temp.renameSync(file.path);
  }
}
