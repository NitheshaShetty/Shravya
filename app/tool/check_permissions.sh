#!/usr/bin/env bash
# Fails if the release APK asks for a permission not on the allowed list,
# above all android.permission.INTERNET (ST-25 spec 4.4, plan 3.7).
#
#   tool/check_permissions.sh <app.apk | aapt-dump.txt> [allowed-list]
#
# A .txt first argument is read as saved `aapt dump permissions` output
# (used to prove the check fails without building an APK).
set -euo pipefail

input="${1:?usage: check_permissions.sh <apk|dump.txt> [allowed-list]}"
allowed_file="${2:-$(dirname "$0")/allowed_permissions.txt}"

if [[ "$input" == *.txt ]]; then
  dump="$(cat "$input")"
else
  sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-${LOCALAPPDATA:-}/Android/Sdk}}"
  tools="$(ls -d "$sdk"/build-tools/*/ | sort -V | tail -1)"
  aapt="${tools}aapt"
  [[ -x "$aapt" ]] || aapt="${tools}aapt.exe"
  dump="$("$aapt" dump permissions "$input")"
fi

asked="$(printf '%s\n' "$dump" | tr -d '\r' |
  sed -n "s/^uses-permission: name='\([^']*\)'.*/\1/p" | sort -u)"
allowed="$(tr -d '\r' < "$allowed_file" | sed 's/#.*//; s/[[:space:]]//g' |
  grep -v '^$' | sort -u)"

extra="$(comm -23 <(printf '%s\n' "$asked") <(printf '%s\n' "$allowed"))"

echo "Permissions asked for:"
printf '  %s\n' $asked
if [[ -n "$extra" ]]; then
  echo
  echo "ERROR: not on the allowed list ($allowed_file):"
  printf '  %s\n' $extra
  if printf '%s\n' "$extra" | grep -qx 'android.permission.INTERNET'; then
    echo "The release app must not have internet access: the privacy policy"
    echo "says Shravya sends nothing."
  fi
  echo "If this is wanted, update docs/privacy-policy.md and"
  echo "docs/store-privacy.md, then the allowed list."
  exit 1
fi
echo "OK: every permission is on the allowed list."
