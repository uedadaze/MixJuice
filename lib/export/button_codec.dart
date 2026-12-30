import '../hud/settings.dart';
import 'dart:convert';
import '../motion/button_settings.dart';
import '../motion/timeline.dart';
import '../presets/design.dart';

class ButtonDocument {
  final String name;
  final Design design;
  const ButtonDocument(this.name, this.design);
  String get mode => design.hud != null
      ? "HP・スコア"
      : design.timeline.custom == null
          ? '簡易'
          : '詳細';
  String get policy => design.hud != null
      ? "連続入力"
      : design.timeline.ignore
          ? '完了まで無視'
          : '現在値から再開';
  String filename(String extension) {
    final clean = name
        .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f\x7f]'), '')
        .trim()
        .replaceAll(RegExp(r'[. ]+$'), '');
    return 'MixJuice_${clean.isEmpty ? "button" : clean}.$extension';
  }

  String encode() => '${const JsonEncoder.withIndent("  ").convert({
            "format": "mixjuice.${design.kind}",
            "formatVersion": 1,
            "name": name,
            "design": design.toJson()
          })}\n';

  static ButtonDocument bytes(List<int> bytes) {
    String text;
    try {
      text = utf8.decode(bytes);
    } on FormatException {
      throw const FormatException('UTF-8で保存されたファイルを選択してください');
    }
    return decode(text);
  }

  static ButtonDocument decode(String text) {
    if (text.startsWith('\ufeff')) text = text.substring(1);
    if (text.trim().isEmpty) throw const FormatException('入力が空です');
    if (text.contains('\uFFFD')) {
      throw const FormatException('文字化けがあります。UTF-8を確認してください');
    }
    final dynamic root;
    try {
      root = jsonDecode(text);
    } on FormatException catch (e) {
      throw FormatException('JSONの構文が不正です（位置 ${e.offset ?? 0}）');
    }
    if (root is! Json || root.containsKey('schemaVersion')) {
      throw const FormatException('単一案の出力ファイルを選択してください');
    }
    final v =
        _object(root, 'ルート', ['format', 'formatVersion', 'name', 'design']);
    if (!['mixjuice.button', 'mixjuice.hud'].contains(v['format'])) {
      throw const FormatException('形式名が違います。単一案の出力ファイルを選択してください');
    }
    if (v['formatVersion'] is! int || v['formatVersion'] != 1) {
      throw const FormatException('未対応のformatVersionです。整数1に対応しています');
    }
    final name = v['name'];
    if (name is! String) throw const FormatException('案名は文字列で指定してください');
    final error = Library.nameError(name);
    if (error != null) throw FormatException('案名に問題があります。$error');
    if (v['format'] == 'mixjuice.hud') {
      if (v['design'] is! Json) {
        throw const FormatException('designの形式が不正です');
      }
      return ButtonDocument(
          name.trim(), Design.hud(HudSettings.parse(v['design'])));
    }
    final d =
        _object(v['design'], 'design', ['motion', 'appearance', 'timeline']);
    final m =
        _object(d['motion'], 'motion', Parameter.values.map((p) => p.name));
    for (final p in Parameter.values) {
      final n = m[p.name];
      if (n is! int || n < p.min || n > p.max || (n - p.min) % p.step != 0) {
        throw FormatException(
            '${p.label}は${p.min}〜${p.max}${p.unit}、${p.step}刻みです');
      }
    }
    final a = _object(d['appearance'], 'appearance', defaults.keys);
    for (final key in defaults.keys) {
      final value = a[key], range = ranges[key];
      if (!(range != null
          ? value is int && value >= range.$1 && value <= range.$2
          : defaults[key] is bool
              ? value is bool
              : validColor(value))) {
        throw FormatException('appearance.$key の型、色または範囲が不正です');
      }
    }
    final t =
        _object(d['timeline'], 'timeline', ['mode', 'retrigger', 'clips']);
    final clips = t['clips'];
    if (clips is! List) {
      throw const FormatException('timeline.clips は配列で指定してください');
    }
    if (!['simple', 'custom'].contains(t['mode']) ||
        t['mode'] == 'simple' && clips.isNotEmpty) {
      throw const FormatException('timeline.mode と区間の指定が不正です');
    }
    if (!['restart', 'ignore'].contains(t['retrigger'])) {
      throw const FormatException('連打方式が不正です');
    }
    final ids = <String>{};
    for (final (i, raw) in clips.indexed) {
      final at = '区間${i + 1}';
      final c = _object(raw, at, [
        'id',
        'event',
        'target',
        'startMs',
        'durationMs',
        'from',
        'to',
        'curve',
        'enabled',
        if (raw is Json && raw['target'] == 'flash') 'color'
      ]);
      final id = c['id'];
      if (id is! String ||
          id.trim().isEmpty ||
          RegExp(r'[\x00-\x1f\x7f]').hasMatch(id)) {
        throw FormatException('$at のIDが不正です');
      }
      if (!ids.add(id)) throw FormatException('$at のIDが重複しています');
      final start = c['startMs'], length = c['durationMs'];
      if (start is! int || length is! int || start < 0 || length < 0) {
        throw FormatException('$at の開始と長さは0以上の整数です');
      }
      if (start > 5000 || length > 5000 - start) {
        throw FormatException('$at の終了が5000 msを超えています');
      }
      if (!events.containsKey(c['event'])) {
        throw FormatException('$at のイベントが不正です');
      }
      if (!targets.containsKey(c['target'])) {
        throw FormatException('$at の対象が不正です');
      }
      if (!curves.containsKey(c['curve'])) {
        throw FormatException('$at のカーブが不正です');
      }
      try {
        ClipSpec.parse(c);
      } catch (_) {
        throw FormatException('$at の始値、終値、色または有効状態が不正です');
      }
    }
    return ButtonDocument(name.trim(), Design.parse(d, 2));
  }

  static Json _object(Object? raw, String at, Iterable<String> keys) {
    if (raw is! Json) throw FormatException('$at はオブジェクトで指定してください');
    for (final key in keys) {
      if (!raw.containsKey(key)) throw FormatException('$at に $key がありません');
    }
    for (final key in raw.keys) {
      if (!keys.contains(key)) throw FormatException('$at に未知のキー $key があります');
    }
    return raw;
  }
}
