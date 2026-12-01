# dotfiles

Sets up an Arch-based machine (CachyOS) from a fresh install: packages, dotfiles, system files,
services and looks.

```
git clone https://github.com/rahmerh/dotfiles.git ~/dotfiles
~/dotfiles/apply
```

It asks its questions first, then runs on its own, showing progress in a panel. Run it again any time:
it only does what isn't done yet. On a fresh machine, run it from the TTY, reboot into the desktop and
run it once more for the parts that need a desktop session (Proton Pass, private repos, Firefox).

Every run keeps its logs in `~/.local/state/dotfiles/runs/`. `./apply --help` lists the options.
