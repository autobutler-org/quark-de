# ADR-0001: Use sway as the compositor with Quark as the shell

## Status

Accepted. Implemented in `4df2b84`.

## Context

Quark DE makes the Quark Flutter Linux app (`quark`, `app_id` `org.autobutler.quark`) the GUI of the OS. Users still
need a web browser and a terminal sometimes, but those sit beside Quark and do not replace it.

What we need from the session:

- Quark fills the screen and is what you see after login.
- Switching between Quark, a browser, and a terminal takes one keystroke.
- It can be listed as a session in a display manager.
- A Quark crash does not leave the user on an empty screen.

## Options

| Option                                 | Pros                                                                                                                      | Cons                                                                                |
| -------------------------------------- | ------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------- |
| **Custom compositor** (wlroots, Smithay) | Full control; Quark could own window management                                                                           | Months of work before anything runs; we would maintain a compositor                 |
| **cage** (kiosk compositor)            | Very small; built for one fullscreen app                                                                                  | Runs only one app, so there is nowhere to put a browser or terminal                 |
| **sway**, configured                   | Workspaces, `assign` rules, fullscreen, and keybinds come built in; packaged in every major distro; controllable over IPC | The whole DE depends on sway's behavior and config syntax; ships tiling we do not need |
| **GNOME / KDE kiosk or shell plugin**  | Mature, full-featured                                                                                                     | Heavy on small ARM boards; a lot of desktop chrome to hide                          |

## Decision

Use sway with a fixed config (`config/sway/config`), started by `session/quark-de`:

- Workspace `1:quark` runs `quark` fullscreen in a respawn loop and is the workspace sway starts on.
- Workspace `2:browser` runs Firefox and `3:terminal` runs `foot`, each placed there by an `app_id` `assign` rule.
- `Super+1`/`2`/`3` switches workspaces, `Super+Tab` goes back to Quark, and `Super+Shift+E` opens the session menu.
- There is no bar, no borders, and no gaps.

## Consequences

- The DE adds almost no code: a sway config, POSIX sh helpers, a `.desktop` session file, and a Makefile.
- The allowlisted IPC bridge (`session/quark-de-ctl`) lets Quark switch workspaces without holding the raw sway socket.
- The browser and terminal are fixed (`firefox`/`firefox-esr`, `foot`) because `assign` needs a known `app_id`.
- Verified by headless sway tests and the nightly QEMU boot smoke test: Flutter's GTK `app_id` under Wayland matches
  `org.autobutler.quark`, and sway starts focused on `1:quark` with Quark fullscreen.
- If we later need custom chrome or window behavior beyond what sway can be configured to do, revisit this decision.
  The likely next step is a custom wlroots compositor.
