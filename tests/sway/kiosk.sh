#!/bin/sh
# The kiosk session starts only Quark fullscreen on 1:quark, with no browser or terminal.
set -eu
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/../lib.sh"

harness_setup
config="$tmp/usr/share/quark-de/sway/kiosk"
sway_start

wait_for 10 app_views_is org.autobutler.quark 1 ||
	fail "kiosk session did not map Quark; log: $(cat "$tmp/sway.log")"
sleep 1
views_up 1 || fail "kiosk session mapped more than one client"
app_views_is firefox 0 || fail "kiosk session started firefox"
app_views_is foot 0 || fail "kiosk session started foot"

fullscreen="$(swaymsg_ -t get_tree | jq -r '.. | objects | select(.app_id? == "org.autobutler.quark") | .fullscreen_mode')"
[ "$fullscreen" = 1 ] || fail "Quark is not fullscreen in kiosk session (fullscreen_mode=$fullscreen)"

echo "ok  kiosk session runs only Quark fullscreen"
