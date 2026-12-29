#!/bin/sh
set -eu
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/../lib.sh"

unit_setup
mkdir -p "$tmp/etc/greetd" "$tmp/home/.config/quark-de/sway"
readonly etc="$tmp/etc"
readonly home="$tmp/home"

stub sway
stub quark
stub foot
stub firefox
stub swayidle
stub swaylock

run_check() {
	env -i HOME="$home" PATH="$tmp/shim:/usr/bin:/bin" QUARK_DE_ETC="$etc" \
		/bin/sh "$repo/session/quark-de" --check >"$tmp/out.log" 2>&1 || :
}

# No auto-login configured: no autologin line printed.
run_check
if grep -q 'autologin' "$tmp/out.log"; then
	fail "quark-de --check printed autologin without auto-login configured: $(cat "$tmp/out.log")"
fi

# greetd initial_session without startup lock: warns.
printf '[initial_session]\ncommand = "quark-de"\nuser = "quark"\n' >"$etc/greetd/config.toml"
run_check
grep -q '^warning  autologin — .*no startup lock' "$tmp/out.log" ||
	fail "quark-de --check did not warn about greetd auto-login without startup lock: $(cat "$tmp/out.log")"

# Adding a startup lock drop-in clears the warning.
printf 'exec swaylock -f\n' >"$home/.config/quark-de/sway/autologin"
run_check
grep -qx 'ok       autologin' "$tmp/out.log" ||
	fail "quark-de --check did not report ok for auto-login with startup lock: $(cat "$tmp/out.log")"

# Missing swaylock with auto-login warns even if drop-in exists.
rm "$tmp/shim/swaylock"
for util in dirname grep awk; do
	ln -s "$(command -v "$util")" "$tmp/shim/$util"
done
env -i HOME="$home" PATH="$tmp/shim" QUARK_DE_ETC="$etc" \
	/bin/sh "$repo/session/quark-de" --check >"$tmp/out.log" 2>&1 || :
grep -q '^warning  autologin — .*without swaylock' "$tmp/out.log" ||
	fail "quark-de --check did not warn about auto-login without swaylock: $(cat "$tmp/out.log")"

# SDDM [Autologin] detection.
rm -f "$etc/greetd/config.toml" "$home/.config/quark-de/sway/autologin"
stub swaylock
printf '[Autologin]\nUser=quark\nSession=quark-de\n' >"$etc/sddm.conf"
run_check
grep -q '^warning  autologin — .*sddm.conf' "$tmp/out.log" ||
	fail "quark-de --check did not detect SDDM auto-login: $(cat "$tmp/out.log")"

echo "ok  autologin guardrails"
