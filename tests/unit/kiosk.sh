#!/bin/sh
set -eu
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/../lib.sh"

unit_setup
readonly kiosk_cfg="$repo/config/sway/kiosk"

# Kiosk config has no browser, terminal, or rescue shell bindings.
for forbidden in foot firefox quark-de-browser quark-de-autostart quark-de-polkit cliphist; do
	if grep -q "$forbidden" "$kiosk_cfg"; then
		fail "config/sway/kiosk must not reference $forbidden"
	fi
done

# Respawn give-up dialog in --kiosk mode must not offer 'Open terminal' or foot.
stub quark 'exit 1'
stub swaymsg 'exit 0'
stub swaynag "printf '%s\n' \"\$*\" >'$tmp/nag.args'; exit 0"
for util in dirname date mkdir rm sleep touch; do
	ln -s "$(command -v "$util")" "$tmp/shim/$util"
done
mkdir -p "$tmp/state"
env -i HOME="$tmp" XDG_STATE_HOME="$tmp/state" PATH="$tmp/shim:$repo/session" \
	/bin/sh "$repo/session/quark-de-respawn" --kiosk 1:quark || :

[ -s "$tmp/nag.args" ] || fail "quark-de-respawn --kiosk did not show the crash-loop bar"
if grep -Eq 'Open terminal|View log|foot' "$tmp/nag.args"; then
	fail "kiosk crash-loop bar offered a terminal: $(cat "$tmp/nag.args")"
fi
grep -q 'Retry' "$tmp/nag.args" || fail "kiosk crash-loop bar missing Retry: $(cat "$tmp/nag.args")"
grep -q 'Log out' "$tmp/nag.args" || fail "kiosk crash-loop bar missing Log out: $(cat "$tmp/nag.args")"

# Install and uninstall handle quark-de-kiosk and its desktop file cleanly.
readonly root="$tmp/root"
make -s -C "$repo" install DESTDIR="$root" PREFIX=/usr >/dev/null
[ -x "$root/usr/bin/quark-de-kiosk" ] || fail "make install did not install quark-de-kiosk"
[ -f "$root/usr/share/quark-de/sway/kiosk" ] || fail "make install did not install sway/kiosk"
[ -f "$root/usr/share/wayland-sessions/quark-de-kiosk.desktop" ] ||
	fail "make install did not install quark-de-kiosk.desktop"
grep -qx 'Exec=/usr/bin/quark-de-kiosk' "$root/usr/share/wayland-sessions/quark-de-kiosk.desktop" ||
	fail "quark-de-kiosk.desktop Exec= was not rewritten"

echo "ok  kiosk session"
