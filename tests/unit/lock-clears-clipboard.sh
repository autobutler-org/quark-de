#!/bin/sh
set -eu
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/../lib.sh"

unit_setup

stub wl-copy "printf 'wl-copy %s\n' \"\$*\" >>'$tmp/calls'"
stub swaylock "printf 'swaylock %s\n' \"\$*\" >>'$tmp/calls'"

env -i PATH="$tmp/shim" /bin/sh "$repo/session/quark-de-lock"
expected='wl-copy --clear
wl-copy --primary --clear
swaylock -f'
got="$(cat "$tmp/calls")"
[ "$got" = "$expected" ] || fail "quark-de-lock calls were:
$got
expected:
$expected"

# Locking still succeeds when wl-copy is missing.
rm "$tmp/shim/wl-copy" "$tmp/calls"
env -i PATH="$tmp/shim" /bin/sh "$repo/session/quark-de-lock"
got="$(cat "$tmp/calls")"
[ "$got" = "swaylock -f" ] || fail "quark-de-lock without wl-copy ran: $got"

echo "ok  lock clears clipboard"
