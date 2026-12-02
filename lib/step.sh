# Helpers for steps. A step runs in its own subshell with stdout and stderr in its log file, so
# anything it prints is for the log only; the panel learns what happens through these helpers.
#
# Environment from apply: REPO, MACHINE (desktop|laptop), UPGRADE (0|1), STATE_DIR,
# STEP_STATUS (the step's status file), STEP_LOG, STEP_NAME, DOTFILES_TTY (1 when a person is at a terminal).

CHANGES=0

status_line() {
    printf '%s\t%s\n' "$1" "${2//$'\n'/ }" >>"$STEP_STATUS"
}

# say <text>: what the step is doing now (the panel shows it while the step runs).
say() {
    status_line say "$*"
    printf '== %s\n' "$*"
}

# changed <text>: something on the machine was changed.
changed() {
    CHANGES=$((CHANGES + 1))
    status_line change "$*"
    printf '== changed: %s\n' "$*"
}

# note <text>: something for the person to do or know, listed after the run.
note() {
    status_line note "$*"
    printf '== note: %s\n' "$*"
}

# skip <reason>: the step can't do its work on this machine yet; ends the step.
skip() {
    status_line skip "$*"
    printf '== skipped: %s\n' "$*"
    exit 0
}

# fail <reason>: ends the step as failed. The reason is shown on the panel, so it must say why.
fail() {
    status_line fail "$*"
    printf '== FAILED: %s\n' "$*"
    exit 1
}

# Any command failing outside a condition ends the step; this logs what, where and the call stack.
step_on_err() {
    local code=$? cmd=$BASH_COMMAND i
    { set +x; } 2>/dev/null
    {
        printf '!! command failed with exit code %s: %s\n' "$code" "$cmd"
        printf '!!   at %s:%s\n' "${BASH_SOURCE[1]}" "${BASH_LINENO[0]}"
        for ((i = 1; i < ${#FUNCNAME[@]}; i++)); do
            printf '!!   in %s() %s:%s\n' "${FUNCNAME[i]}" "${BASH_SOURCE[i + 1]:-?}" "${BASH_LINENO[i]}"
        done
    } >&2
    status_line fail "'${cmd:0:80}' exited $code (${BASH_SOURCE[1]##*/}:${BASH_LINENO[0]})"
}

# live <cmd...>: runs a command, showing its latest output line on the panel. Output goes to the log.
# When the command fails, the step fails with the command and its last line of output.
live() {
    local line code last
    {
        code=0
        "$@" 2>&1 || code=$?
        printf '\n__live_exit=%s\n' "$code"
    } | {
        { set +x; } 2>/dev/null
        shopt -s extglob
        while IFS= read -r line; do
            if [[ $line == __live_exit=* ]]; then
                printf '%s' "${line#*=}" >"$STEP_STATUS.exit"
                continue
            fi
            printf '%s\n' "$line"
            line="${line//$'\e'\[*([0-9;?])[a-zA-Z]/}"
            line="${line//[[:cntrl:]]/}"
            if [[ -n ${line// /} ]]; then
                printf '%s' "${line:0:200}" >"$STEP_STATUS.live"
            fi
        done
    }
    code="$(cat "$STEP_STATUS.exit" 2>/dev/null || echo 1)"
    last="$(cat "$STEP_STATUS.live" 2>/dev/null || true)"
    rm -f "$STEP_STATUS.exit"
    : >"$STEP_STATUS.live"
    if ((code != 0)); then
        fail "$1 exited $code: ${last:-no output}"
    fi
}

# terminal_begin <why> / terminal_end: the panel steps aside and this step gets the terminal.
terminal_begin() {
    [[ ${DOTFILES_TTY:-0} == 1 ]] || fail "$1: needs a person at a terminal, run ./apply from one"
    status_line tty "$1"
    until [[ -e $STEP_STATUS.granted ]]; do
        sleep 0.1
    done
    rm -f "$STEP_STATUS.granted"
}

terminal_end() {
    status_line untty ""
}

# on_terminal <cmd...>: runs a command on the terminal (between terminal_begin/end), recording the
# session in the log too. Returns the command's exit code.
on_terminal() {
    local cmd
    printf -v cmd '%q ' "$@"
    script --quiet --return --flush --append --command "$cmd" "$STEP_LOG" <&"$UI_FD" >&"$UI_FD" 2>&1
}

# put_file <src> <dst> [mode]: installs a root-owned file when its content or mode differs.
put_file() {
    local src=$1 dst=$2 mode=${3:-0644} dir tmp

    if sudo test -f "$dst" && sudo cmp -s "$src" "$dst" \
        && [[ $(sudo stat -c %a "$dst") == "${mode#0}" ]]; then
        return 0
    fi
    # The log keeps what is replaced: the old mode, and how the content differed.
    if sudo test -f "$dst"; then
        printf 'replacing %s (mode %s, wanted %s):\n' "$dst" "$(sudo stat -c %a "$dst")" "${mode#0}"
        sudo diff -u --label "$dst (was)" --label "$dst (now)" "$dst" "$src" || true
    fi
    dir="$(dirname "$dst")"
    sudo install -d -o root -g root -m 0755 "$dir"
    tmp="$dir/.${dst##*/}.dotfiles-new"
    sudo install -o root -g root -m "$mode" -T "$src" "$tmp"
    sudo mv -fT "$tmp" "$dst"
    changed "$dst"
}

# put_user_file <src> <dst>: copies a file into the home dir when its content differs.
put_user_file() {
    if cmp -s "$1" "$2"; then
        return 0
    fi
    if [[ -f $2 ]]; then
        printf 'replacing %s:\n' "$2"
        diff -u --label "$2 (was)" --label "$2 (now)" "$2" "$1" || true
    fi
    install -D -m 0644 -T "$1" "$2"
    changed "${2/#$HOME/\~}"
}

# enable_unit [--user] [--boot] <unit...>: enables (and starts, unless --boot) units not yet enabled.
enable_unit() {
    local scope=() start=(--now) unit

    while [[ $1 == --* ]]; do
        case $1 in
            --user) scope=(--user) ;;
            --boot) start=() ;;
        esac
        shift
    done
    for unit; do
        systemctl "${scope[@]}" is-enabled --quiet "$unit" && continue
        if ((${#scope[@]})); then
            systemctl --user enable "${start[@]}" "$unit"
        else
            sudo systemctl enable "${start[@]}" "$unit"
        fi
        changed "enabled $unit"
    done
}

# link <target> <link>: a symlink, made or corrected when it doesn't point at target.
link() {
    [[ -L $2 && $(readlink "$2") == "$1" ]] && return 0
    mkdir -p "$(dirname "$2")"
    ln -sfnT "$1" "$2"
    changed "linked ${2/#$HOME/\~}"
}

# clone <url> <dir>: clones a repo that isn't there yet. Existing clones are left as they are.
clone() {
    [[ -d $2/.git ]] && return 0
    say "Cloning ${2/#$HOME/\~}"
    git clone "$1" "$2"
    changed "cloned ${2/#$HOME/\~}"
}

has_github_ssh() {
    local out
    out="$(ssh -o BatchMode=yes -o ConnectTimeout=10 -T git@github.com 2>&1 || true)"
    printf 'github ssh: %s\n' "$out"
    [[ $out == *"successfully authenticated"* ]]
}

# claude_logged_in: Claude Code has a login (the status goes to the log, without the email).
claude_logged_in() {
    local out
    out="$(claude auth status --json 2>&1 || true)"
    printf 'claude auth status: %s\n' "$(jq -c 'del(.email)' <<<"$out" 2>/dev/null || printf '%s' "$out")"
    [[ $(jq -r .loggedIn <<<"$out" 2>/dev/null) == true ]]
}

# A graphical session, where the desktop keyring is unlocked (Proton Pass keeps its login there).
in_desktop_session() {
    [[ -n ${WAYLAND_DISPLAY:-}${DISPLAY:-} ]]
}

# stamp_matches <name> <value> / stamp_set <name> <value>: remembers inputs of work done before.
stamp_matches() {
    [[ -f $STATE_DIR/stamps/$1 && $(<"$STATE_DIR/stamps/$1") == "$2" ]]
}

stamp_set() {
    mkdir -p "$STATE_DIR/stamps"
    printf '%s' "$2" >"$STATE_DIR/stamps/$1"
}
