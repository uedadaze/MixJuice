# MixJuice

ゲームUIの押し心地を試すためのFlutterアプリ。現在は起動確認用のボタンとカウンターのみ。

## VS Codeで起動する（macOS）

1. Flutter SDKをPATHに追加し、Flutter拡張をインストールする。ターミナルで `flutter doctor -v` を実行し、使用するプラットフォームを確認する。
2. クローンしたMixJuiceフォルダを直接開く。AndroidエミュレーターまたはiOSシミュレーターを起動し、VS Code下部で端末を選ぶ。
3. 「MixJuice」を選択してF5。初回は端末側のFlutter SDKでAndroid・iOSプロジェクトを生成し、依存を取得する。初回はネット接続が必要になる場合がある。
4. 「決定」を押して回数が増えれば起動確認完了。

## ターミナルから確認する場合

```sh
bash tool/prepare.sh
flutter analyze
flutter test
flutter devices
flutter run
```

Androidは `flutter build apk --debug`、MacのiOSシミュレーターは `flutter build ios --simulator --debug` でビルドできる。iOS実機はXcodeで署名設定が必要。

初回生成後はandroid/、ios/、pubspec.lockを確認してGitに追加する。既存のプラットフォームフォルダは再生成しない。配布前に開発用識別子 com.example を自分のものに変更する。
