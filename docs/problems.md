# Problems

Errors met before, by symptom.

## mesa-git and mesa are in conflict

- **Seen as**: Packages fails with `yay exited 1: error: failed to prepare transaction (conflicting
  dependencies)`; the log shows `mesa-git-... and mesa-... are in conflict. Remove mesa? [y/N]`.
- **Cause**: steam needs a `vulkan-driver`. With `--noconfirm` yay takes provider 1, which on CachyOS
  is `mesa-git`.
- **Fix**: `vulkan_drivers()` in `steps/10-packages.sh` adds the driver for the GPU (from
  `/sys/class/drm/card*/device/vendor`) when no `vulkan-driver` is installed. Add a vendor there if
  a new GPU brand shows up.

## ya: failed to resolve Git symlink target (File name too long)

- **Seen as**: Dotfiles fails with `ya exited 1: File name too long (os error 36)`; the log shows
  `failed to resolve Git symlink target ~/.cache/yazi/packages/<hash>/chmod.yazi/LICENSE`.
- **Cause**: a package cache left by an older `ya` (seen after yazi 26.9.1); a fresh cache works.
- **Fix**: `rm -rf ~/.cache/yazi/packages`, then run `./apply dotfiles` again.
