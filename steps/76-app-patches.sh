title="App patches"

# Tray icons for Spotify and Proton Mail Bridge. The patches live in /usr/local/lib/dotfiles/ (from
# system/app-patches/), and pacman hooks run them again after every update of those apps; this step
# runs them for the first time and catches up if a hook couldn't.
run() {
    local patch out
    for patch in patch-spotify-icons patch-proton-bridge; do
        out="$(sudo "/usr/local/lib/dotfiles/$patch")"
        printf '%s: %s\n' "$patch" "$out"
        if [[ -n $out ]]; then
            changed "$out"
        fi
    done
}
