title="GitHub CLI"

# gh keeps its token in the desktop keyring, and logs in through the browser.
run() {
    login_on_terminal "GitHub" "opens the browser" gh auth status --hostname github.com -- \
        gh auth login --hostname github.com --git-protocol ssh --web --skip-ssh-key
}
