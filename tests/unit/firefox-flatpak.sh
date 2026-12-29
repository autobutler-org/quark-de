#!/bin/sh
set -eu
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/../lib.sh"

unit_setup
mkdir -p "$tmp/home"

stub sway
stub quark
stub foot
stub swayidle
stub swaylock
stub flatpak "case \"\$1\" in
info) [ \"\$2\" = org.mozilla.firefox ] ;;
run) printf '%s\n' \"\$*\" >'$tmp/flatpak.calls'; env >'$tmp/flatpak.env' ;;
esac"
for util in dirname grep env; do
	ln -s "$(command -v "$util")" "$tmp/shim/$util"
done

# quark-de-browser prefers Flatpak org.mozilla.firefox and strips SWAYSOCK/I3SOCK.
env -i PATH="$tmp/shim" SWAYSOCK=/tmp/fake.sock I3SOCK=/tmp/fake.sock \
	/bin/sh "$repo/session/quark-de-browser" https://example.com
grep -qx 'run org.mozilla.firefox https://example.com' "$tmp/flatpak.calls" ||
	fail "quark-de-browser did not launch Flatpak Firefox: $(cat "$tmp/flatpak.calls")"
if grep -Eq '^(SWAYSOCK|I3SOCK)=' "$tmp/flatpak.env"; then
	fail "quark-de-browser leaked SWAYSOCK/I3SOCK to Flatpak Firefox"
fi

# quark-de --check accepts Flatpak Firefox even when distro firefox is absent.
env -i HOME="$tmp/home" PATH="$tmp/shim" /bin/sh "$repo/session/quark-de" --check >"$tmp/out.log" 2>&1 || :
grep -qx 'ok       org.mozilla.firefox (flatpak)' "$tmp/out.log" ||
	fail "quark-de --check did not recognize Flatpak Firefox: $(cat "$tmp/out.log")"

# sway config assigns org.mozilla.firefox to $browser.
grep -q 'org\\.mozilla\\.firefox' "$repo/config/sway/config" ||
	fail "config/sway/config does not match org.mozilla.firefox app_id"

echo "ok  firefox flatpak confinement"
