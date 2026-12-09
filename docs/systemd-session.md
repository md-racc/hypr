# systemd-managed session daemons

Long-running daemons run as systemd user units bound to
`graphical-session.target` instead of being started from autostart
(`hl.on("hyprland.start", …)` in `conf/machine/autostart.lua`). Supervision
(`Restart=on-failure`), `journalctl --user -u <unit>` logs, and clean
shutdown ordering — without adopting uwsm. The launcher stays
`start-hyprland`.

## How it works

1. Autostart runs one line:
   `dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP DISPLAY && { systemctl --user stop xdg-desktop-portal …; systemctl --user start hyprland-session.target; }`
   The first half pushes the Wayland env into the systemd user manager
   (units have `ConditionEnvironment=WAYLAND_DISPLAY`); the `&&` matters —
   both halves must run in one `hl.exec_cmd` so the import completes before
   the target starts. (Hyprland 0.57 also imports `WAYLAND_DISPLAY`,
   `XDG_CURRENT_DESKTOP` and `HYPRLAND_INSTANCE_SIGNATURE` itself, safe mode
   included; ours is kept for the ordering guarantee.)
2. `systemd/hyprland-session.target` (this repo) has
   `BindsTo=graphical-session.target`, so starting it pulls
   `graphical-session.target` up, which starts every enabled unit that is
   `WantedBy=graphical-session.target`.
3. Session exit goes through `scripts/session-exit`, which stops
   `graphical-session.target` (stopping all `PartOf=` units) before
   `hyprctl dispatch exit`.

## Units

| Unit | Source | Runs |
|---|---|---|
| hypridle.service | package | idle lock/dpms/suspend |
| hyprsunset.service | package | night light |
| fnott.service | package | notifications (Type=dbus) |
| cliphist-text.service | `systemd/` | clipboard history (text) |
| cliphist-image.service | `systemd/` | clipboard history (image) |
| nextcloud-client.service | `systemd/` | file sync: `scripts/nc-sync` (sync at start, after local changes, every 5 min; `NC_URL`/`NC_USER`/`NC_PASSWORD` from `~/.config/nextcloud-sync.env`) |
| vault-check.service | `systemd/` | once at login: `vw-setup --check --notify` (dotfiles). Silent when the vault's pieces work (fuzzel starts, rbw's pinentry, the picker's tools); one critical notification otherwise. Reads only, never unlocks. Skipped where `~/.local/bin/vw-setup` is missing |
| unit-failed-notify@.service | `systemd/` | `OnFailure=` target: journal line (`journalctl --user -t unit-failed`), marker in `~/.local/state/unit-failed/`, then a best-effort critical toast (`scripts/unit-failed-notify`) |
| failed-units-check.timer/.service | `systemd/` | 2 min after login + hourly: every failed system and user unit, reported once per failure; markers of recovered units are removed |
| fnott.service.d/restart.conf | `systemd/` (drop-in, symlinked) | restart fnott after a compositor crash |
| org.freedesktop.Notifications.service | `dbus-1/services/` (D-Bus service file, symlinked into `~/.local/share/dbus-1/services/`) | a notification sent while fnott is down starts `fnott.service`, not a bare `/usr/bin/fnott`: nothing is spawned before the compositor is up, and after a crash the unit's restart rules apply |
| hyprsunset.service.d/restart.conf | `systemd/` (drop-in, symlinked) | restart hyprsunset every 2 s (not 100 ms) after a compositor crash, so the start limit holds |
| hypridle.service.d/crash-logs.conf | `systemd/` (drop-in, symlinked) | `ExecStartPre`: `scripts/hypr-crash-logs` saves a crashed Hyprland's log (`/run` only) to `~/.local/state/hypr-crashes/` |

**Failures are loud, not loops.** nextcloud-client, cliphist-*, fnott and hyprsunset (drop-ins) use `RestartMode=direct`
(an auto-restart skips the failed state, so `OnFailure=` doesn't fire per retry) with a start limit
(nextcloud: 10 in 15 min; the others: 10 in 2 min) and `OnFailure=unit-failed-notify@%n.service`.
Before this, a missing env file failed nextcloud-client 40k times in a week (`RestartSec=5` escapes the
default 5-in-10 s limit) while `systemctl --user --failed` stayed empty. nc-sync exits 3 after 6 failed
syncs in a row while online (`RestartPreventExitStatus=3`). List the marker dir (or wait for the toast /
the hourly check) to see what is broken; `systemctl --user reset-failed <unit> && systemctl --user start <unit>`
after fixing it.

Repo units are enabled **by absolute path** (`systemctl --user enable
~/.config/hypr/systemd/foo.service`), which symlinks back into the repo —
edit the repo file, `systemctl --user daemon-reload`, done.

No polkit agent on purpose: terminal commands (`systemctl`, `pkexec`,
`udisksctl`) prompt in the terminal via their built-in fallback agent, which
handles roci's fingerprint fine (empty Enter → sensor). GUI-only admin tools
get "not authorized". Decided 2026-10-02 after a fuzzel agent couldn't submit
an empty field for the fingerprint path.

Still started from autostart: eww (per-machine window set; zion opens both
windows with one `eww open-many`), wallpaper-restore (one-shot),
gnome-keyring on rocinante only (its gnome-keyring-daemon.socket is masked;
zion's socket-activated unit is the keyring there).

## New machine / laptop runbook

```sh
cd ~/.config/hypr && git pull
sudo pacman -S --needed hyprsunset   # if not yet installed
./scripts/setup-session-services     # links + enables everything, idempotent; refuses to run from a worktree
```

Then either relogin, or take over live without one:

```sh
# import env + start the target (same line autostart runs)
dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP DISPLAY
systemctl --user start hyprland-session.target
```

Verify: `systemctl --user status graphical-session.target` is active and
`systemctl --user --failed` is empty.

## Notes

- `setup-session-services` skips hyprsunset.service if the binary is
  missing and prints a warning.
- If a unit shows `condition failed` (ConditionEnvironment), the env
  import didn't happen — rerun the `dbus-update-activation-environment`
  line from a terminal inside the session.
- Do NOT `systemctl --user enable hyprland-session.target` itself — it is
  started by autostart, not at user-manager boot.
- Portals can be D-Bus-activated before the env import runs; they then
  have no `WAYLAND_DISPLAY` (gtk portal crash-loops, termfilechooser's
  kitty fails with "DISPLAY environment variable is missing", so file
  dialogs never open). Autostart therefore stops the portal units after
  the import; D-Bus re-activates them on demand with the right env. Live
  fix: `systemctl --user restart xdg-desktop-portal xdg-desktop-portal-termfilechooser`.
