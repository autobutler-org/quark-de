#!/bin/sh
# Locking the session clears the Wayland clipboard before starting swaylock.
set -eu
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/../lib.sh"

for cmd in wl-copy wl-paste; do
	command -v "$cmd" >/dev/null || fail "$cmd not found: sudo apt install wl-clipboard"
done

harness_setup
stub swaylock ": >'$tmp/locked'"
sway_start

wayland_display() {
	for sock in "$runtime"/wayland-*; do
		case "$sock" in
		*.lock) ;;
		*) [ -S "$sock" ] && basename "$sock" && return 0 ;;
		esac
	done
	return 1
}

display="$(wayland_display)" || fail "sway did not create a Wayland socket in $runtime"

session_run() {
	sway_env env WAYLAND_DISPLAY="$display" "$@"
}

clipboard_has() {
	[ "$(session_run wl-paste --no-newline 2>/dev/null || :)" = "$1" ]
}

session_run wl-copy 'vault-secret-value' </dev/null >/dev/null 2>&1
wait_for 5 clipboard_has 'vault-secret-value' ||
	fail "wl-copy did not populate the clipboard"

swaymsg_ exec quark-de-lock
wait_for 5 test -e "$tmp/locked" || fail "quark-de-lock did not invoke swaylock"

if [ -n "$(session_run wl-paste --no-newline 2>/dev/null || :)" ]; then
	fail "clipboard still had data after locking: $(session_run wl-paste --no-newline 2>/dev/null || :)"
fi
echo "ok  lock clears clipboard in sway"
