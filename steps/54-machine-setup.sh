title="Machine setup"

# The rest of the setup is in the knowledge hub (setup.md): global Claude rules, the projects, the map.
# Claude does it headless, once, with the answers asked here; what needs Bas comes back as notes.

hub="$HOME/projects/knowledge-hub"

ask() {
    pref machine_setup >/dev/null && return 0
    if ui_confirm "Let Claude finish this machine's setup from the knowledge hub (once)?" yes; then
        pref_set machine_setup pending
    else
        pref_set machine_setup skipped
    fi
}

applies() {
    [[ $(pref machine_setup) == pending ]]
}

run() {
    local projects leave_out prompt result line

    [[ -f $hub/setup.md ]] || skip "the knowledge hub isn't cloned yet (Projects step)"
    claude_logged_in || skip "Claude Code isn't logged in yet (Claude Code step)"

    # Projects to offer: the first column of the table in map/projects.md, minus those apply clones.
    # shellcheck disable=SC2016 # backticks are literal
    projects="$(grep -oP '^\| `\K[^`]+' "$hub/map/projects.md" | grep -vxE 'knowledge-hub|the-sky')" \
        || fail "no projects found in the table in $hub/map/projects.md"
    mapfile -t projects <<<"$projects"

    terminal_begin "Pick the projects to leave out"
    ui_pick_many "Leave any projects off this machine?" "${projects[@]}" \
        || fail "no answer to which projects to leave out"
    leave_out="${REPLY//$'\n'/, }"
    terminal_end

    prompt="Set up this machine: follow setup.md from step 1. This run is unattended (claude -p from
~/dotfiles/apply): nobody can answer, so don't ask. Bas answered these up front:
- The machine is a $MACHINE (hostname $HOSTNAME).
- Projects to leave out: ${leave_out:-none}.
For this run:
- Step 4 (secrets): read or copy no secret at all. List each one this machine needs instead.
- Step 2: keep rules from the restored ~/.claude/CLAUDE.md that the template lacks, and list them.
- Step 5: list the projects with a '## New machine' section.
- Anything that needs Bas's say: leave it undone and list it.
End with your report and nothing else: one line per thing Bas should know or do, each starting
with 'NOTE: '."

    say "Claude is setting up this machine"
    live claude_setup "$prompt"

    result="$(jq -r 'select(.type == "result") | .result // empty' "$RUN_DIR/54-machine-setup.jsonl")"
    [[ -n $result ]] || fail "Claude gave no result (stream in $RUN_DIR/54-machine-setup.jsonl)"
    while IFS= read -r line; do
        if [[ $line == NOTE:* ]]; then
            note "${line#NOTE: }"
        fi
    done <<<"$result"

    pref_set machine_setup 'done'
    changed "Claude set up this machine (its session is in the log)"
}

# claude_setup <prompt>: runs Claude headless in the hub. The raw stream is kept next to the log; the
# log and the panel get one line per message and tool call. Tracing is off (live runs this in a subshell):
# the last line is the reason the step gives when it fails.
claude_setup() {
    { set +x; } 2>/dev/null
    local stream="$RUN_DIR/54-machine-setup.jsonl" code=0 error

    (cd "$hub" && claude -p "$1" \
        --add-dir "$HOME/.claude" "$HOME/projects" \
        --permission-mode auto --permission-prompts none \
        --output-format stream-json --verbose) \
        | tee "$stream" \
        | jq --unbuffered -r '
            select(.type == "assistant") | .message.content[]
            | if .type == "text" then .text
              elif .type == "tool_use" then
                "> \(.name) \(.input.command // .input.file_path // .input.pattern // .input.description // "")"
              else empty end' \
        || code=$?

    error="$(jq -r 'select(.type == "result" and .is_error) | "\(.subtype): \(.result // "")"' "$stream")"
    if [[ -n $error ]]; then
        printf 'claude result: %s\n' "$error"
        return 1
    fi
    return "$code"
}
