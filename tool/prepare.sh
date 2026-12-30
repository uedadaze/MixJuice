#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
command -v flutter >/dev/null || { echo 'Flutter SDK を PATH に追加してください。' >&2; exit 1; }
if [[ ! -d android || ! -d ios ]]; then
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT
  flutter create --platforms=android,ios --project-name=mix_juice --no-pub "$tmp/mix_juice"
  for platform in android ios; do
    if [[ ! -e "$platform" ]]; then
      cp -R "$tmp/mix_juice/$platform" .
    fi
  done
fi
flutter pub get
