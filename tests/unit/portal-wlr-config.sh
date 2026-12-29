#!/bin/sh
set -eu
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/../lib.sh"

unit_setup
readonly root="$tmp/root"
readonly portal_cfg="$root/usr/share/quark-de/xdg/xdg-desktop-portal-wlr/config"

make -s -C "$repo" install DESTDIR="$root" PREFIX=/usr >/dev/null
[ -f "$portal_cfg" ] || fail "make install did not install $portal_cfg"
grep -qxF 'chooser_type=dmenu' "$portal_cfg" ||
	fail "xdg-desktop-portal-wlr config does not set chooser_type=dmenu"
grep -q '^chooser_cmd=' "$portal_cfg" ||
	fail "xdg-desktop-portal-wlr config does not set chooser_cmd"

grep -q 'dbus-update-activation-environment.*XDG_CONFIG_DIRS' "$repo/config/sway/config" ||
	fail "config/sway/config does not export XDG_CONFIG_DIRS to dbus-update-activation-environment"

echo "ok  portal-wlr explicit screen-share chooser"
