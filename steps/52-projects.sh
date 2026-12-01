title="Projects"

# Private repos this machine needs, over SSH (the Proton Pass SSH agent holds the key).
run() {
    local sky="$HOME/projects/the-sky" hub="$HOME/projects/knowledge-hub" fresh_hub=0

    if [[ ! -d $sky/.git || ! -d $hub/.git ]] && ! has_github_ssh; then
        skip "no SSH access to GitHub yet (Proton Pass SSH agent): log in to Proton Pass, then run ./apply again"
    fi

    export GIT_SSH_COMMAND="ssh -o BatchMode=yes -o ConnectTimeout=10"

    # The knowledge hub holds the rest of the machine setup (projects, their services, Claude Code).
    [[ -d $hub/.git ]] || fresh_hub=1
    clone git@github.com:rahmerh/knowledge-hub.git "$hub"
    hooks "$hub"
    if ((fresh_hub)); then
        note "For the rest of the setup: cd ~/projects/knowledge-hub && claude, then ask it to set up this machine"
    fi

    # the-sky: the theme picker and the sudo and pinentry prompts.
    clone git@github.com:rahmerh/the-sky.git "$sky"
    hooks "$sky"
    link "$sky/bin/theme-picker" "$HOME/.local/bin/theme-picker"
    link "$sky/bin/sky-sudo" "$HOME/.local/bin/sky-sudo"
    link "$sky/sky/services/askpass.sh" "$HOME/.local/bin/sky-askpass"
    link "$sky/sky/services/pinentry.sh" "$HOME/.local/bin/sky-pinentry"
}

hooks() {
    if [[ $(git -C "$1" config --get core.hooksPath || true) != .githooks ]]; then
        git -C "$1" config core.hooksPath .githooks
        changed "commit hooks on in ${1/#$HOME/\~}"
    fi
}
