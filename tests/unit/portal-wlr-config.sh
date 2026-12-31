#!/bin/sh
# xdg-desktop-portal-wlr finds a config that asks which screen to share, in both sessions.
set -eu
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/../lib.sh"

unit_setup
readonly root="$tmp/root"
readonly portal_dir="$root/etc/xdg/xdg-desktop-portal-wlr"

make -s -C "$repo" install DESTDIR="$root" PREFIX=/usr >/dev/null

# It tries /etc/xdg/xdg-desktop-portal-wlr/<name> for each name in XDG_CURRENT_DESKTOP, in order, then "config"
# there. It never reads XDG_CONFIG_DIRS or $PREFIX/share.
for session in quark-de quark-de-kiosk; do
	desktop="$(sed -n 's/^export XDG_CURRENT_DESKTOP=\([^: ]*\).*/\1/p' "$root/usr/bin/$session")"
	[ -n "$desktop" ] || fail "$session does not export XDG_CURRENT_DESKTOP"
	cfg="$portal_dir/$desktop"
	[ -f "$cfg" ] || fail "make install did not put a screen-sharing config where $session's portal reads it: $cfg"
	grep -qxF 'chooser_type=dmenu' "$cfg" || fail "$cfg does not set chooser_type=dmenu"
	grep -q '^chooser_cmd=.' "$cfg" || fail "$cfg does not set chooser_cmd"
done
[ ! -e "$portal_dir/config" ] || fail "make install changed screen sharing for other desktops"

for cfg in config kiosk; do
	grep -q 'dbus-update-activation-environment.*XDG_CURRENT_DESKTOP' "$repo/config/sway/$cfg" ||
		fail "config/sway/$cfg does not pass XDG_CURRENT_DESKTOP to the portal"
done

make -s -C "$repo" uninstall DESTDIR="$root" PREFIX=/usr >/dev/null
[ ! -e "$portal_dir" ] || fail "make uninstall left $portal_dir behind"

echo "ok  portal-wlr explicit screen-share chooser"
