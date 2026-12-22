title="Claude Code"

# Claude Code logs in through the browser; its login is never restored from a backup.
run() {
    login_on_terminal "Claude Code" "opens the browser" claude_logged_in -- claude auth login
}
