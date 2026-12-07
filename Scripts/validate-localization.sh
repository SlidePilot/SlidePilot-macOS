#!/bin/bash
# Validate the zh-Hans localization pack against the current Base resources.
# Usage: Scripts/validate-localization.sh [project-root]
set -uo pipefail

ROOT="${1:-$(cd "$(dirname "$0")/.." && pwd)}"
cd "$ROOT" || exit 1

fail=0
ok() { printf '  OK   %s\n' "$*"; }
bad() { printf '  FAIL %s\n' "$*"; fail=1; }

decode() {
  # Localizable.strings is UTF-16LE with BOM; interface .strings are UTF-8.
  if head -c 2 "$1" | od -An -tx1 | tr -d ' \n' | grep -qi '^fffe'; then
    iconv -f UTF-16LE -t UTF-8 "$1" 2>/dev/null
  else
    cat "$1"
  fi
}
keys() {
  decode "$1" | grep -o '"[^"]*"[[:space:]]*=' | sed -E 's/[[:space:]]*=$//' | sort -u
}

echo "== 1. Eight zh-Hans resources exist and lint clean =="
files=(
  "SlidePilot/zh-Hans.lproj/Localizable.strings"
  "SlidePilot/zh-Hans.lproj/Main.strings"
  "SlidePilot/Views/Preferences/zh-Hans.lproj/GeneralPreferences.strings"
  "SlidePilot/Views/Preferences/zh-Hans.lproj/RemotePreferences.strings"
  "SlidePilot/Views/Preferences/zh-Hans.lproj/RemoteVerificationViewController.strings"
  "SlidePilot/Views/Preferences/zh-Hans.lproj/TrustedDevicesViewController.strings"
  "SlidePilot/Views/LayoutEditor/zh-Hans.lproj/LayoutEditor.strings"
  "SlidePilot/Views/Presentation/zh-Hans.lproj/PointerEditor.strings"
)
for f in "${files[@]}"; do
  if [ ! -f "$f" ]; then bad "missing $f"; continue; fi
  if plutil -lint "$f" >/dev/null 2>&1; then ok "$f"; else bad "plutil -lint failed: $f"; fi
done

echo "== 2. Localizable.strings keys match en =="
en=SlidePilot/en.lproj/Localizable.strings
zh=SlidePilot/zh-Hans.lproj/Localizable.strings
missing=$(comm -23 <(keys "$en") <(keys "$zh"))
extra=$(comm -13 <(keys "$en") <(keys "$zh"))
if [ -z "$missing$extra" ]; then
  ok "$(keys "$zh" | wc -l | tr -d ' ') code keys match en exactly"
else
  [ -n "$missing" ] && bad "keys missing in zh: $missing"
  [ -n "$extra" ] && bad "obsolete keys in zh: $extra"
fi

echo "== 3. Interface keys: Base -> zh-Hans =="
tmp=$(mktemp)
bases=("SlidePilot/Base.lproj/Main.storyboard")
while IFS= read -r x; do bases+=("$x"); done < <(find SlidePilot/Views -path '*Base.lproj/*.xib' | sort)
for b in "${bases[@]}"; do
  dir=$(dirname "$b")
  zhdir=${dir/Base.lproj/zh-Hans.lproj}
  n=$(basename "$b"); n=${n%.*}
  target="$zhdir/$n.strings"
  if [ ! -f "$target" ]; then bad "missing $target"; continue; fi
  if ! ibtool --export-strings-file "$tmp" "$b" 2>/dev/null; then bad "ibtool export failed: $b"; continue; fi
  missing=$(comm -23 <(keys "$tmp") <(keys "$target") | tr '\n' ' ')
  if [ -z "$missing" ]; then
    ok "$b: $(keys "$tmp" | wc -l | tr -d ' ') keys covered"
  else
    bad "$b: untranslated keys: $missing"
  fi
done
rm -f "$tmp"

echo "== 4. Project registration =="
grep -q '<string>zh-Hans</string>' SlidePilot/Info.plist && ok "Info.plist declares zh-Hans" || bad "Info.plist missing zh-Hans"
grep -q '"zh-Hans",' SlidePilot.xcodeproj/project.pbxproj && ok "project.pbxproj lists zh-Hans region" || bad "project.pbxproj missing zh-Hans region"
for f in "${files[@]}"; do
  grep -q "zh-Hans.lproj/$(basename "$f")" SlidePilot.xcodeproj/project.pbxproj || bad "not registered in Xcode: $f"
done

echo
if [ "$fail" -eq 0 ]; then echo "ALL CHECKS PASSED"; else echo "VALIDATION FAILED"; fi
exit $fail
