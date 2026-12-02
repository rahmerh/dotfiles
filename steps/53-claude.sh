title="Claude Code"

# Claude Code logs in through the browser; its login is never restored from a backup.
run() {
    claude_logged_in && return 0
    in_desktop_session || skip "log in from the desktop: run ./apply again in niri"

    terminal_begin "Log in to Claude Code"
    { set +x; } 2>/dev/null
    if ! ui_confirm "Log in to Claude Code now? (opens the browser)"; then
        set -x
        terminal_end
        skip "not logged in; run ./apply again to log in"
    fi
    set -x
    if ! on_terminal claude auth login; then
        terminal_end
        fail "claude auth login failed (session in the 53-claude log)"
    fi
    terminal_end

    claude_logged_in || fail "Claude Code still isn't logged in after logging in"
    changed "logged in to Claude Code"
}
