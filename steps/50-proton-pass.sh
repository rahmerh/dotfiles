title="Proton Pass"

# pass-cli keeps its login in the desktop keyring: without it, it falls back to the kernel keyring,
# which the proton-pass user services can't see and which a reboot clears.
export PROTON_PASS_LINUX_KEYRING=dbus

pass_logged_in() {
    pass-cli info >/dev/null 2>&1
}

run() {
    local before=$CHANGES

    login_on_terminal "Proton Pass" "passwords, SSH keys" pass_logged_in -- pass-cli login --interactive
    enable_unit --user proton-pass-ssh-agent.service proton-pass-sync.timer

    # The hourly timer keeps the password cache and SSH config in sync; sync now only after a new
    # login or when the timer is new.
    if ((CHANGES > before)); then
        say "Syncing logins and SSH config"
        "$HOME/.local/bin/proton-pass-sync"
        changed "synced logins and SSH config"
    fi
}
