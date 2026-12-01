title="GitHub CLI"

# gh keeps its token in the desktop keyring, and logs in through the browser.
run() {
    if gh auth status --hostname github.com >/dev/null 2>&1; then
        return 0
    fi
    in_desktop_session || skip "log in from the desktop: run ./apply again in niri"

    terminal_begin "Log in to the GitHub CLI"
    { set +x; } 2>/dev/null
    if ! ui_confirm "Log in to the GitHub CLI now? (opens the browser)"; then
        set -x
        terminal_end
        skip "not logged in; run ./apply again to log in"
    fi
    set -x
    if ! on_terminal gh auth login --hostname github.com --git-protocol ssh --web --skip-ssh-key; then
        terminal_end
        fail "gh auth login failed (session in the 51-github log)"
    fi
    terminal_end

    gh auth status --hostname github.com || fail "gh still isn't logged in after logging in"
    changed "logged in to GitHub"
}
