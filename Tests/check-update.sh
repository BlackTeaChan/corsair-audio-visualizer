#!/bin/bash
set -euo pipefail
a="${1:?Provide original app}"
b="${2:?Provide update app}"
requirement() {
    /usr/bin/codesign -d -r- "$1" 2>&1 | sed -n 's/^designated => //p'
}
digest() {
    /usr/bin/codesign -dvvv "$1" 2>&1 | sed -n 's/^CDHash=//p'
}
first=$(requirement "$a")
second=$(requirement "$b")
hashA=$(digest "$a")
hashB=$(digest "$b")
[[ -n "$first" && -n "$second" && -n "$hashA" && -n "$hashB" && "$hashA" != "$hashB" ]] || { echo "Need two distinct signed builds with designated requirements." >&2; exit 1; }
/usr/bin/codesign --verify --strict --deep -R="$first" "$b"
/usr/bin/codesign --verify --strict --deep -R="$second" "$a"
echo "PASS: $hashA and $hashB meet each other's designated requirements."
