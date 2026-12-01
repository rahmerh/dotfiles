title="Proton Pass"

# pass-cli keeps its login in the desktop keyring: without it, it falls back to the kernel keyring,
# which the proton-pass user services can't see and which a reboot clears.
export PROTON_PASS_LINUX_KEYRING=dbus

run() {
    local fresh=0

    if ! pass-cli info >/dev/null 2>&1; then
        in_desktop_session || skip "log in from the desktop: run ./apply again in niri"
        terminal_begin "Log in to Proton Pass"
        { set +x; } 2>/dev/null
        if ! ui_confirm "Log in to Proton Pass now? (passwords, SSH keys)"; then
            set -x
            terminal_end
            skip "not logged in; run ./apply again to log in"
        fi
        set -x
        if ! on_terminal pass-cli login --interactive; then
            terminal_end
            fail "pass-cli login failed (session in the 50-proton-pass log)"
        fi
        terminal_end
        pass-cli info >/dev/null || fail "pass-cli still isn't logged in after logging in"
        changed "logged in to Proton Pass"
        fresh=1
    fi

    local before=$CHANGES
    enable_unit --user proton-pass-ssh-agent.service proton-pass-sync.timer

    # The hourly timer keeps the password cache and SSH config in sync; sync now only when it's new.
    if ((fresh || CHANGES > before)); then
        say "Syncing logins and SSH config"
        "$HOME/.local/bin/proton-pass-sync"
        changed "synced logins and SSH config"
    fi
}
