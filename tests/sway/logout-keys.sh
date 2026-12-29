#!/bin/sh
set -eu
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/../lib.sh"

command -v wtype >/dev/null || {
	echo "skip log-out keys: wtype not found (sudo apt install wtype)"
	exit 0
}

harness_setup

logout_block() {
	sed -n '/^bindsym .mod+Shift+e /,/^}/p' "$1"
}
[ -n "$(logout_block "$repo/config/sway/config")" ] || fail "config/sway/config has no log-out keys"
[ "$(logout_block "$repo/config/sway/config")" = "$(logout_block "$repo/config/sway/fallback")" ] ||
	fail "the log-out keys differ between config/sway/config and config/sway/fallback"

rm -f "$tmp/shim/swaynag"
stub quark-de-hint
stub quark-de-logout "printf '%s\\n' \"\${1:-logout}\" >>'$tmp/calls'"
stub swaylock "echo lock >>'$tmp/calls'"
sway_start
wait_for 10 views_up 3 || fail "the session did not map its three clients"

for sock in "$runtime"/wayland-*; do
	case "$sock" in *.lock) continue ;; esac
	display="$sock"
done

keys() {
	kill -0 "$sway_pid" 2>/dev/null || fail "the test sway is gone; not sending keys"
	case "${display:-}" in
	"$runtime"/wayland-*) ;;
	*) fail "WAYLAND_DISPLAY '${display:-}' is not the test sway's socket; not sending keys" ;;
	esac
	sway_env env WAYLAND_DISPLAY="$display" wtype "$@"
}

mode_is() {
	[ "$(swaymsg_ -t get_binding_state | jq -r .name)" = "$1" ]
}

bar_up() {
	for pid in $(session_pids); do
		[ "$(cat "/proc/$pid/comm" 2>/dev/null)" = swaynag ] && return 0
	done
	return 1
}

bar_down() {
	! bar_up
}

open_bar() {
	keys -M logo -M shift -k e -m shift -m logo
	wait_for 5 bar_up || fail "Super+Shift+E did not open the log-out bar"
	wait_for 5 mode_is logout || fail "the log-out keys are not on while the bar is up"
}

closed() {
	wait_for 5 bar_down || fail "$1 left the log-out bar up"
	wait_for 5 mode_is default || fail "$1 left the log-out keys on"
}

called() {
	[ "$(cat "$tmp/calls" 2>/dev/null)" = "$1" ]
}

for case in e:logout l:lock s:suspend p:poweroff r:reboot; do
	key="${case%%:*}" want="${case#*:}"
	rm -f "$tmp/calls"
	open_bar
	keys "$key"
	sleep 0.5
	[ ! -e "$tmp/calls" ] || fail "typing '$key' without Super ran $(cat "$tmp/calls")"
	keys -M logo -k "$key" -m logo
	wait_for 5 called "$want" || fail "Super+$key ran '$(cat "$tmp/calls" 2>/dev/null)', not $want"
	closed "Super+$key"
done

rm -f "$tmp/calls"
open_bar
keys -k Escape
closed Esc
[ ! -e "$tmp/calls" ] || fail "Esc ran $(cat "$tmp/calls")"

open_bar
for pid in $(session_pids); do
	[ "$(cat "/proc/$pid/comm" 2>/dev/null)" = swaynag ] && kill "$pid"
done
closed "dismissing the bar with the mouse"
echo "ok  log-out bar works from the keyboard"
