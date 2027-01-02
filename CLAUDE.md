# dotfiles

Sets up an Arch-based machine (CachyOS) from a fresh install, from a bare TTY up: packages, dotfiles,
system files, services, looks. `./apply` is idempotent: run it any time, it only does what isn't done.
Code: `apply` (runner), `lib/` (UI, step helpers), `steps/` (one file per step), `home/` (stowed into
`~`), `system/` (copied into `/`), `assets/` (fonts), `test/fresh-install`.

## Running

- `./apply`, `./apply --upgrade` (also full system, Rust, cargo tools, Firefox theme upgrade),
  `./apply firefox fonts` (only steps whose file name contains a word). `./apply --help`.
- Order: questions (answers in `.prefs`, git-ignored, `key=value` per line) → one sudo password (kept
  alive) → steps in file order, hands-off → summary with what changed, skipped, failed, and next steps.
- A step that needs a person (Proton Pass login, NAS password, picking a backup) asks the runner for
  the terminal: the panel steps aside, then comes back.
- Without a terminal (stdout not a tty) it prints one line per step and can't ask: unanswered
  questions abort, so seed `.prefs` (see `test/fresh-install`).
- Fresh machine flow: run from the TTY → reboot into SDDM/niri → run again from kitty. Steps that need
  the desktop (Proton Pass login, GitHub clones, Claude login, Firefox profile) skip with a reason until then.

## Logs

`~/.local/state/dotfiles/runs/<YYYY-MM-DD_HH-MM-SS>/`, newest 10 kept, `runs/latest` links the newest.
- `apply.log`: host, OS, terminal, repo commit + dirty files, `.prefs`, each step's start, result,
  duration, exit code and reason, the summary.
- `NN-name.log`: the step's full output with `set -x` tracing (`+ [ms since start] file:line func():`),
  and on failure `!! command failed with exit code N: <cmd>` with file, line and call stack.
- Nothing a step prints reaches the screen; the panel only shows status (see "Steps").

## Steps

`steps/NN-name.sh`, run in order, each in its own subshell under `set -Eeuo pipefail` with stdin from
`/dev/null` and output into its log. A step sets `title=` and defines `run()`; optionally `ask()`
(questions, asked before the run), `applies()` (false: left out on this machine) and `critical=1` (a
failure stops the rest). Helpers in `lib/step.sh`: `say` (current activity), `changed`, `note`
(shown after the run), `skip <reason>`, `fail <reason>`, `live [--allow <code>]... <cmd>` (shows its latest output line;
fails with the command and its last line, but returns an allowed exit code), `put_file` (root file, only when content or mode differs; the log keeps the old mode and a diff),
`put_user_file` (also logs a diff), `enable_unit [--user] [--boot]`, `link`, `clone`, `terminal_begin/end` (tracing off
in between; `fail`/`skip` give the terminal back themselves) + `on_terminal <cmd>` (recorded into the log
with `script`), `login_on_terminal <service> <hint> <check...> -- <login...>` (the login steps), `stamp_matches/stamp_set`.
- A step's result: failed (non-zero exit), skipped (`skip`), changed (any `changed`), else up to date.
  Every change must go through a check first, so a second run reports "up to date".
- `sudo` in steps is `lib/bin/sudo` (first on PATH, also for yay/makepkg): `sudo -n`, so a missing
  ticket fails in the log instead of hanging on an invisible prompt.
- Status protocol: the step appends `kind<TAB>text` lines to `$RUN_DIR/.status/<step>` (`say change
  note skip fail tty untty`); `.live` holds the latest output line; the runner grants the terminal by
  creating `.granted`.

| Step | Does |
|---|---|
| 10-packages | yay (from yay-bin), multilib, rustup with a default Rust stable (AUR builds need cargo), sway left off the login screen (`NoExtract`; it is only for the-sky's tests), repo + AUR packages (lists in the file; desktop/laptop extras); only missing ones unless `--upgrade` |
| 12-toolchains | Rust nightly and components, cargo-only tools, uv Pythons, seconv |
| 20-restore | once, if asked: pick a NAS backup and rsync it into `~` (secrets, listed in `lib/secrets.sh`, and `~/dotfiles` excluded) |
| 30-dotfiles | stow `home/` (folders linked whole into the repo made real folders first; real files and links stow doesn't own are replaced, a file's diff logged; never a repo file itself), stale links removed, yazi plugins |
| 32-system-files | `system/<group>/<path>` → `/<path>` as root; daemon-reload, sysctl load |
| 34-account | groups (plugdev docker libvirt; not `input`, which lets any program read every key), bash as login shell |
| 36-git | git identity only where git has none (asked; an existing ~/.gitconfig identity is never replaced), user.useConfigOnly, pull.rebase, dotfiles remote over SSH, `.githooks` |
| 40-services | sddm (at boot) and its folder for the sky (`/var/lib/dotfiles/sddm`), docker, ufw, bluetooth (laptop), user timers, openrgb (desktop), NVIDIA docker runtime |
| 42-firewall | ufw: deny in, allow out, deny routed, logging low, on |
| 44-backups | if asked: NAS key, `/var/lib/backup-system/config`, backup timer + notifier; `lib/secrets.sh` stays out |
| 50-proton-pass | login (desktop session only), SSH agent + sync timer |
| 51-github | `gh auth login` in the browser, git over SSH (desktop session only); gh is for the API, not cloning |
| 52-projects | link `~/projects/dotfiles` to this repo (an agora address), clone knowledge-hub and the-sky over SSH, their hooks, the-sky's bin links |
| 53-claude | `claude auth login` in the browser (desktop session only) |
| 54-machine-setup | once, if asked: `claude -p` runs the hub's `setup.md` headless (auto mode, no secrets), projects to leave out asked first; its `NOTE:` lines become notes, raw stream in `54-machine-setup.jsonl` in the run dir |
| 60-firefox | policies (search, homepage, extensions), profile `user.js`, the Velo theme (`~/projects/velo`, cloned from the NAS; its `install.sh`), and once per Firefox version Velo's `test/check.sh` (a note when the look changed, another when a screenshot failed) |
| 70-fonts, 74-desktop | fonts to `/usr/local/share/fonts`, gsettings |
| 76-app-patches | Spotify and Proton Bridge tray icons (scripts in `system/app-patches`, re-run by pacman hooks) |

## UI

`lib/ui.sh`, pure bash. Modes: fancy (unicode, truecolour or 256), console (`TERM=linux`: CP437 glyphs,
16 colours; `DOTFILES_ASCII=1` forces it), plain (no tty). The live panel runs in the alternate
screen with `stty -echo`, redraws every ~70 ms with no forks per frame, and windows the step list on
short terminals. Ctrl-C sends INT, then TERM, to the running step's process tree.

## Testing

- `bash -n` and `shellcheck -s bash -x --exclude=SC1091,SC2034,SC2154` on touched files.
- `test/fresh-install [--desktop]`: runs apply twice in a fresh CachyOS container (unattended, seeded
  `.prefs`). Fails when a step fails, the second run changes anything, or a step is skipped that isn't in
  the script's `expected_skips`. Step logs are copied to
  `~/.local/state/dotfiles-fresh-install/`. It can't test the desktop session or hardware.
- `test/dotfiles`: the Dotfiles step on homes that already have files (temp folders, real stow). Seconds.
- `test/clone`: a failed or working `clone`, through the Projects and Firefox steps (temp folders, real git). Seconds.
- `test/firefox`: which profile the Firefox step writes its settings to, and its notes on the Velo check (made-up
  profiles in temp folders). Seconds.
- `test/machine-setup`: the Machine setup step with a fake Claude: its notes, and a failed run that stays pending
  (temp folders). Seconds.
- `test/backups`: restore, the Backups step and `backup-system` in a container without a network, the NAS a
  folder in it. Seconds.
- `test/xvfb-run`: what a program under the `xvfb-run` wrapper gets to see of the live desktop (real Xvfb, no
  windows). Seconds.
- The ones that take seconds take words to pick tests by name and share `test/lib.sh`; run the one whose step
  (or `lib/step.sh`) you touch.
- `test/vm [--snapshot|--reset|--delete]`: a quickemu CachyOS VM (SDL window, VirGL) for the whole flow by
  hand; config in `~/.local/share/dotfiles-vm/`. It uses the real NAS, GitHub, Proton Pass and Claude.

## Rules

- Packages come from pacman/AUR (the lists in `steps/10-packages.sh`); no global npm installs, cargo
  only for tools Arch doesn't package.
- A package installed by hand that a machine will need again (build tools too, e.g. for rebuilding
  quickshell) goes into those lists right away, in its own dotfiles commit.
- One current way of doing things: no migration or legacy branches in steps.
- `system/` files are installed as root with the repo file's mode; keep paths mirrored.
- This repo is Bas's own: commits never get a `Co-Authored-By: Claude` line or any other Claude attribution,
  and the README never gets the AI badge.

## Decisions

- No full upgrade on every run: a rerun should take seconds. New packages always come with `-Syu`,
  because Arch doesn't support partial upgrades.
- AUR diffs aren't reviewed during a run (it must be hands-off); they're in the packages log.
- Tray-icon patches are pacman hooks, so app updates don't undo them between runs.
- Firefox extensions are installed by policy, so they work before a profile exists.
- `home/.local/bin/xvfb-run` shadows the real one and takes Wayland out of the environment, so hidden windows stay
  hidden. Not covered: `/usr/bin/xvfb-run` by full path, `Xvfb` started directly (it is only the server; the program
  gets its environment from the caller, who unsets `WAYLAND_DISPLAY`), and systemd user
  units that don't put `~/.local/bin` in PATH.

See `docs/problems.md` for errors met before.
