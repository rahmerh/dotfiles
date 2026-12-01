title="Desktop look"

# gsetting <schema> <key> <value>: sets a GNOME setting that differs.
gsetting() {
    gsettings list-schemas | grep -qx "$1" || return 0
    if [[ $(gsettings get "$1" "$2") != "$3" ]]; then
        gsettings set "$1" "$2" "$3"
        changed "$1 $2"
    fi
}

run() {
    [[ -S ${XDG_RUNTIME_DIR:-/run/user/$UID}/bus ]] || skip "no session bus for gsettings: run ./apply again after logging in"
    gsetting org.gnome.desktop.interface color-scheme "'prefer-dark'"
    gsetting org.blueman.general symbolic-status-icons true
}
