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

## pacman -S of one package: 404 or "signature is invalid"

- **Seen as**: `sudo pacman -S <package>` fails with `failed retrieving file '<package>-<version>...':
  The requested URL returned error: 404`, or `signature from "CachyOS <admin@cachyos.org>" is invalid`
  (the mirror's 404 page saved as the package).
- **Cause**: the local package lists are old, so pacman asks for a version the mirrors no longer have.
  Arch doesn't support installing without a full upgrade.
- **Fix**: install with the upgrade: add the package to `steps/10-packages.sh` and run
  `./apply packages`, or `sudo pacman -Syu <package>`. Never `pacman -S` alone or `-Sy` alone.

## pacman -Syu: "cannot resolve" or "breaks dependency"

- **Seen as**: `warning: cannot resolve "pcre2=10.50", a dependency of "lib32-pcre2"`, or `installing
  dotnet-runtime (11...) breaks dependency 'dotnet-runtime-10.0' required by pinta`, then `failed to
  prepare transaction (could not satisfy dependencies)`.
- **Cause**: one repo lags another for a day or two: CachyOS's `cachyos-v3` behind Arch's multilib, or an
  app (pinta) not yet rebuilt for a new runtime. Every mirror shows the same, so ranking mirrors won't help.
- **Fix**: hold back only the packages named, for this one upgrade:
  `sudo pacman -Syu --ignore 'lib32-pcre2,dotnet-*,aspnet-*,netstandard-*' <package>`. The next upgrade a
  few days later takes them along.
