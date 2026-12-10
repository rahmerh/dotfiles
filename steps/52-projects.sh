title="Projects"

# Private repos this machine needs, over SSH (the Proton Pass SSH agent holds the key).
run() {
    local sky="$HOME/projects/the-sky" hub="$HOME/projects/knowledge-hub"

    # The dotfiles live outside ~/projects; linked in, bode gives them a mail address like any project.
    link "$REPO" "$HOME/projects/dotfiles"

    if [[ ! -d $sky/.git || ! -d $hub/.git ]] && ! has_github_ssh; then
        skip "no SSH access to GitHub yet (Proton Pass SSH agent): log in to Proton Pass, then run ./apply again"
    fi

    export GIT_SSH_COMMAND="ssh -o BatchMode=yes -o ConnectTimeout=10"

    # The knowledge hub holds the rest of the machine setup (the Machine setup step).
    clone git@github.com:rahmerh/knowledge-hub.git "$hub"
    hooks "$hub"

    # the-sky: the theme picker and the sudo and pinentry prompts.
    clone git@github.com:rahmerh/the-sky.git "$sky"
    hooks "$sky"
    link "$sky/bin/theme-picker" "$HOME/.local/bin/theme-picker"
    link "$sky/bin/sky-sudo" "$HOME/.local/bin/sky-sudo"
    link "$sky/sky/services/askpass.sh" "$HOME/.local/bin/sky-askpass"
    link "$sky/sky/services/pinentry.sh" "$HOME/.local/bin/sky-pinentry"
    # Its Go programs (the theme-picker CLI, Drift's prompt pictures), built again when a source is newer.
    if [[ ! -x $sky/bin/theme-picker || ! -x $sky/bin/drift-stars ||
        -n $(find "$sky" \( -name '*.go' ! -name '*_test.go' -o -name go.mod -o -name go.sum \) \( -newer "$sky/bin/theme-picker" -o -newer "$sky/bin/drift-stars" \) -print -quit) ]]; then
        live make -C "$sky" build
        changed "the-sky's Go programs built"
    fi
}

hooks() {
    if [[ $(git -C "$1" config --get core.hooksPath || true) != .githooks ]]; then
        git -C "$1" config core.hooksPath .githooks
        changed "commit hooks on in ${1/#$HOME/\~}"
    fi
}
