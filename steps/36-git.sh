title="Git"

ssh_remote="git@github.com:rahmerh/dotfiles.git"

ask() {
    if ! pref git_user_name >/dev/null; then
        ui_input "Your name for git commits" "$(git config --global --get user.name || true)" || return 1
        [[ -n $REPLY ]] || return 1
        pref_set git_user_name "$REPLY"
    fi
    if ! pref git_user_email >/dev/null; then
        ui_input "Your email for git commits" "$(git config --global --get user.email || true)" || return 1
        [[ -n $REPLY ]] || return 1
        pref_set git_user_email "$REPLY"
    fi
}

# git_set <key> <value>: sets a global git setting that differs.
git_set() {
    if [[ $(git config --global --get "$1" || true) != "$2" ]]; then
        git config --global "$1" "$2"
        changed "git $1"
    fi
}

run() {
    git_set user.name "$(pref git_user_name)"
    git_set user.email "$(pref git_user_email)"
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
