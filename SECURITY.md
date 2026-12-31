# Security Policy

Quark DE is the desktop session on devices that hold people's photos, documents, and passwords. We take reports seriously.

## Supported Versions

Only the latest release is supported. Devices auto-update from the release feed, and fixes ship in the next tag rather
than as backports — there are no maintained release branches.

Check which quark-de commit or release you installed. The current release is listed on the
[releases page](https://github.com/autobutler-org/quark-de/releases).

## Reporting a Vulnerability

**Do not open a public issue.** File a private security advisory:

<https://github.com/autobutler-org/quark-de/security/advisories/new>

Please include:

- What you found, and which component it affects
- Steps to reproduce
- The version you tested
- What an attacker could actually do with it, and what access they'd need first

We'll acknowledge the report, tell you whether we consider it a vulnerability, and let you know when a fix is out. If
you'd like credit in the advisory, say so and tell us how you want to be named.

Please give us a chance to ship a fix before publishing. Devices auto-update, but not instantly.

## In scope

- Authentication and session handling — login, setup, recovery phrases, token lifetime
- Vault cryptography and anything that could expose stored credentials
- Path traversal or unauthorized file access through the API
- Anything reachable from outside the home network, including remote access and the update mechanism
- Privilege escalation on the device, especially around USB mounting
- The release pipeline, the OS images, and dependency supply chain
- Anything that sends user data off the device

That last one matters most. Quark's entire premise is that your data stays in your house. If you find something that
contradicts that — a request to a third party, telemetry, a file leaving the device — report it as a vulnerability even
if nothing is technically "exploitable."

## Trust boundary: the sway IPC socket

sway listens on an IPC socket (`$SWAYSOCK`, also exported as `$I3SOCK`) in `$XDG_RUNTIME_DIR`. Any process running
as the desktop user can connect to it and send any command: `exec` a program, `exit` the session, rebind keys,
reconfigure inputs and outputs. sway has no per-client IPC policy; the i3-style `ipc` and `security` blocks were
removed in sway 1.0, so there is nothing in the config to restrict it.

**Same UID means full session control.** The socket's owner and the `0700` runtime directory keep other users out,
and that is the only boundary. A compromised process running as the desktop user (a browser exploit, a malicious
Quark plugin, a dependency of Quark) can drive the whole session.

What Quark DE does about it:

- The browser starts via `quark-de-browser`, which strips `SWAYSOCK` and `I3SOCK` from its environment both at
  login and when `Super+2` relaunches it. When Flatpak `org.mozilla.firefox` is installed, `quark-de-browser`
  prefers it over the unsandboxed distro binary so Firefox runs inside the Flatpak sandbox without direct access to
  `$HOME` or `$XDG_RUNTIME_DIR` (using portals for downloads). Without Flatpak, stripping the env vars is defense
  in depth only, not a boundary, because a same-UID process can still find the socket in `$XDG_RUNTIME_DIR`.
- `bindsym --locked` is used only for media and brightness keys. Locking is `swaylock`, which uses the
  ext-session-lock protocol: an IPC client cannot dismiss it, and no key binding that acts on the session may be
  `--locked`.

- Quark never gets the raw socket. `quark-de-ctl guard` hands it an allowlisting socket as `SWAYSOCK`
  (`$XDG_RUNTIME_DIR/quark-de-ctl.<pid>.sock`, mode 0600). Each request is matched against a fixed table
  (`quark-de-ctl -h`) and mapped to a fixed action; Quark's text never reaches sway, so `exec`, `exit`, `reload`
  and `;` or `,` chains are rejected. Other apps still have the raw socket, so treat the bridge as defense in
  depth too.

Rules for the bridge: add a command only as a new fixed entry in that table, and never build a sway command from
text a user, a file, the network or a plugin supplied.

Not done here, and tracked as a follow-up: running network-facing services (such as the Quark backend) under a
separate UID from the desktop user. Until that exists, an RCE in anything running as the desktop user is full
control of the session.

## Clipboard handling

On Wayland, any focused client can read the clipboard, and any process running as the desktop user can query it
with `wl-paste`.

What Quark DE does about it:

- `quark-de-clipboard store` skips any clipboard offer that carries the `x-kde-passwordManagerHint` MIME type, so
  secrets copied from Quark's vault or another password manager are not written to `cliphist` history.
- `quark-de-lock` clears both the regular and primary Wayland clipboards (`wl-copy --clear` and
  `wl-copy --primary --clear`) before invoking `swaylock`, so copied secrets do not linger across lock cycles.
- Automatic timed clearing of vault copies (30–60 seconds) is handled by the Quark app itself when it copies a
  vault secret.

## Screen capture and sharing

sway exposes `wlr-screencopy` and `ext-image-copy-capture` to any Wayland client running as the desktop user;
per-client filtering depends on upstream sway `security-context` support.

What Quark DE does about it:

- `config/xdg-desktop-portal-wlr/config` sets `chooser_type=dmenu` with `wofi --dmenu --prompt "Share screen"`, so
  portal screen-sharing requests require an explicit user choice instead of silently approving by default (and fail
  closed if `wofi` is absent).
- `make install` puts it at `/etc/xdg/xdg-desktop-portal-wlr/Quark`. `xdg-desktop-portal-wlr` reads that file only
  when `XDG_CURRENT_DESKTOP` names `Quark`, which both sessions set, so other desktops keep their own settings. On
  NixOS the module sets the same two options through `xdg.portal.wlr.settings`, for every wlroots desktop.
- Your own `~/.config/xdg-desktop-portal-wlr/config` (or `Quark`) comes first and replaces it, so keep a chooser in
  it.

## Auto-login

Enabling display-manager auto-login (such as `greetd` `initial_session`, GDM `AutomaticLoginEnable`, SDDM
`[Autologin]`, or LightDM `autologin-user`) into Quark DE gives anyone who powers on or reboots the device
immediate access to the session, browser, and terminal unless the session locks immediately on startup.

If you use auto-login on a device with sensitive data:

- Install `swaylock` and lock immediately on startup by adding `exec quark-de-lock` (or `exec swaylock -f`) in
  `~/.config/quark-de/sway/autologin`.
- Run `quark-de --check`: it detects common display-manager auto-login configs and warns if `swaylock` or a
  startup lock drop-in is missing.

## Out of scope

- Attacks requiring physical access to an unlocked device. The threat model assumes the box is in your home; if someone
  is standing over it, they have already won.
- The wide-open state before first-boot setup completes. This is documented and intentional — see
  [docs/auth.md](docs/auth.md).
- Scanner output with no demonstrated impact
- Missing hardening headers or best-practice deviations with no path to exploitation
- Denial of service against your own device by your own request

If you're unsure whether something is in scope, file the advisory anyway and let us decide.

## Non-critical concerns

Hardening ideas, defense-in-depth improvements, and non-exploitable concerns can go in the public tracker using the
[security issue template](https://github.com/autobutler-org/quark-de/issues/new?template=security.yaml).
