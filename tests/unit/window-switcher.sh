#!/bin/sh
set -eu
# shellcheck source=tests/lib.sh
. "$(dirname "$0")/../lib.sh"

unit_setup

grep -qxF 'bindsym Mod1+Tab exec quark-de-switcher' "$repo/config/sway/config" ||
	fail "Alt+Tab is not bound to quark-de-switcher in config/sway/config"

cat >"$tmp/tree.json" <<'JSON'
{
  "nodes": [
    {
      "type": "output",
      "name": "HDMI-A-1",
      "nodes": [
        {
          "type": "workspace",
          "name": "1:quark",
          "nodes": [
            { "id": 101, "type": "con", "pid": 1001, "app_id": "org.autobutler.quark", "name": "Quark" }
          ]
        },
        {
          "type": "workspace",
          "name": "2:browser",
          "nodes": [
            { "id": 202, "type": "con", "pid": 1002, "app_id": "firefox", "name": "Mozilla Firefox" }
          ]
        }
      ]
    }
  ]
}
JSON

stub swaymsg "if [ \"\$1\" = -t ]; then cat '$tmp/tree.json'; else printf '%s\n' \"\$*\" >>'$tmp/swaymsg.calls'; fi"
stub wofi "grep '202'"
for util in jq grep cut cat; do
	ln -s "$(command -v "$util")" "$tmp/shim/$util"
done

# Focus mode focuses the selected container id.
env -i PATH="$tmp/shim" /bin/sh "$repo/session/quark-de-switcher"
grep -qxF -- '-q [con_id=202] focus' "$tmp/swaymsg.calls" ||
	fail "quark-de-switcher did not focus selected window: $(cat "$tmp/swaymsg.calls")"

# Close mode kills the selected container id.
rm -f "$tmp/swaymsg.calls"
env -i PATH="$tmp/shim" /bin/sh "$repo/session/quark-de-switcher" --close
grep -qxF -- '-q [con_id=202] kill' "$tmp/swaymsg.calls" ||
	fail "quark-de-switcher --close did not close selected window: $(cat "$tmp/swaymsg.calls")"

echo "ok  window switcher"
