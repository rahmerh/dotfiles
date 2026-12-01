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
