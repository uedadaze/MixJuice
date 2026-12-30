#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/../.."
dir=$(mktemp -d)
trap 'rm -f "$dir/model.cs" "$dir/check.exe"; rmdir "$dir"' EXIT
{
  echo 'using System; using System.Collections.Generic; using System.Globalization; namespace MixJuice.Generated {'
  for file in test/fixtures/phase6/*.cs; do
    echo "public sealed class $(basename "$file" .cs) {"
    sed -n '/BEGIN MODEL/,/END MODEL/p' "$file"
    echo '}'
  done
  echo '}'
} > "$dir/model.cs"
mcs -out:"$dir/check.exe" "$dir/model.cs" samples/unity/Phase6Checks.cs
mono "$dir/check.exe"
