title="Git"

ssh_remote="git@github.com:rahmerh/dotfiles.git"

# The git identity is git's own: apply only sets one on a machine that has none, and never replaces
# what's in ~/.gitconfig (that's where it gets changed, e.g. to GitHub's noreply address).
ask() {
    local key pref_key question
    for key in user.name user.email; do
        git config --global --get "$key" >/dev/null && continue
        pref_key="git_${key/./_}"
        pref "$pref_key" >/dev/null && continue
        question="Your name for git commits"
        [[ $key == user.email ]] && question="Your email for git commits"
        ui_input "$question" || return 1
        [[ -n $REPLY ]] || return 1
        pref_set "$pref_key" "$REPLY"
    done
}

# git_set <key> <value>: sets a global git setting that differs.
git_set() {
    if [[ $(git config --global --get "$1" || true) != "$2" ]]; then
        git config --global "$1" "$2"
        changed "git $1"
    fi
}

run() {
    local key
    for key in user.name user.email; do
        if ! git config --global --get "$key" >/dev/null; then
            git_set "$key" "$(pref "git_${key/./_}")"
        fi
    done
    # No commits with an email git made up from the username and hostname.
    git_set user.useConfigOnly true
    git_set pull.rebase true
    git_set init.defaultBranch main

    # Fresh machines clone over https (no SSH keys yet); push over SSH from here on.
    if [[ $(git -C "$REPO" remote get-url origin) != "$ssh_remote" ]]; then
        git -C "$REPO" remote set-url origin "$ssh_remote"
        changed "dotfiles remote is now $ssh_remote"
    fi
    if [[ $(git -C "$REPO" config --get core.hooksPath || true) != .githooks ]]; then
        git -C "$REPO" config core.hooksPath .githooks
        changed "dotfiles commit hooks on"
    fi
}
