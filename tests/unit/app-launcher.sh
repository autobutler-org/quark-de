#!/bin/sh
set -eu
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/../lib.sh"

unit_setup

grep -qxF "bindsym \$mod+space exec quark-de-launcher" "$repo/config/sway/config" ||
	fail "Super+Space is not bound to quark-de-launcher in config/sway/config"

# Prefers fuzzel when installed.
stub fuzzel "printf 'fuzzel %s\n' \"\$*\" >'$tmp/calls'"
stub wofi "printf 'wofi %s\n' \"\$*\" >'$tmp/calls'"
env -i PATH="$tmp/shim" /bin/sh "$repo/session/quark-de-launcher"
grep -q '^fuzzel' "$tmp/calls" || fail "quark-de-launcher did not prefer fuzzel: $(cat "$tmp/calls")"

# Falls back to wofi --show drun when fuzzel is absent.
rm "$tmp/shim/fuzzel" "$tmp/calls"
env -i PATH="$tmp/shim" /bin/sh "$repo/session/quark-de-launcher"
grep -q '^wofi --show drun --allow-images --prompt Apps' "$tmp/calls" ||
	fail "quark-de-launcher did not run wofi --show drun: $(cat "$tmp/calls")"

# Warns via swaynag when neither is installed.
rm "$tmp/shim/wofi" "$tmp/calls"
stub swaynag "printf '%s\n' \"\$*\" >'$tmp/nag'"
if env -i PATH="$tmp/shim" /bin/sh "$repo/session/quark-de-launcher"; then
	fail "quark-de-launcher succeeded without fuzzel or wofi"
fi
grep -q 'sudo apt install wofi' "$tmp/nag" || fail "missing launcher did not show install hint: $(cat "$tmp/nag")"

echo "ok  app launcher"
