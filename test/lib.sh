# Shared by the step tests (test/backups, test/clone, test/dotfiles, test/firefox, test/machine-setup) and
# test/xvfb-run. Each test is a function test_<what happens>, run in its own subshell with a fresh temp folder $T.
# A test script defines fresh_machine (sets HOME, REPO and the rest up in $T) and may define fake_outside
# (replaces what a step reaches outside the test).

SOURCE_DIR="$(realpath "$(dirname -- "${BASH_SOURCE[0]}")/..")"

# run_tests [word...]: runs every test_ function, or those whose name contains a word. No errexit here: as
# in apply, it would be switched off inside the tests by any condition around them.
run_tests() {
    local name word wanted code failed=0 count=0 out
    out="$(mktemp)"
    while read -r _ _ name; do
        [[ $name == test_* ]] || continue
        wanted=$((!$#))
        for word; do [[ $name == *"$word"* ]] && wanted=1; done
        ((wanted)) || continue
        count=$((count + 1))
        (
            set -Eeuo pipefail
            T="$(mktemp -d)"
            trap 'rm -rf "$T"' EXIT
            export STATE_DIR="$T/state" STEP_STATUS="$T/status" STEP_LOG="$T/step.log" STEP_NAME=test
            export MACHINE=laptop UPGRADE=0 DOTFILES_TTY=0
            mkdir -p "$STATE_DIR"
            fresh_machine
            "$name"
        ) >"$out" 2>&1 &
        wait "$!"
        code=$?
        name=${name#test_}
        if ((code)); then
            failed=$((failed + 1))
            printf 'FAIL  %s\n' "${name//_/ }"
            sed 's/^/      /' "$out"
        else
            printf 'ok    %s\n' "${name//_/ }"
        fi
    done < <(declare -F)
    rm -f "$out"
    printf '\n%s tests, %s failed\n' "$count" "$failed"
    ((count && !failed))
}

# run_step <step name>: runs a real step's run() as apply does, with the real lib/step.sh. Sets STEP_CODE;
# what it reported is in $STEP_STATUS, its output in $STEP_LOG.
run_step() {
    : >"$STEP_STATUS"
    (
        exec </dev/null >>"$STEP_LOG" 2>&1
        . "$SOURCE_DIR/lib/prefs.sh"
        . "$SOURCE_DIR/lib/step.sh"
        # shellcheck disable=SC1090
        . "$SOURCE_DIR/steps/$1.sh"
        if declare -F fake_outside >/dev/null; then fake_outside; fi
        set -Eeuo pipefail
        trap step_on_err ERR
        set -x
        run
    ) &
    if wait "$!"; then STEP_CODE=0; else STEP_CODE=$?; fi
}

die() {
    printf '%s\n' "$*"
    if [[ -f $STEP_LOG ]]; then
        printf 'end of the step log:\n'
        tail -n 15 "$STEP_LOG"
    fi
    exit 1
}

step_succeeded() { ((STEP_CODE == 0)) || die "the step failed ($STEP_CODE)"; }
step_failed() { ((STEP_CODE != 0)) || die "the step should have failed"; }

# reported <kind> <text>: the step reported a change, note, skip or fail containing text.
reported() {
    grep -qF -- "$2" <<<"$(grep -P "^$1\t" "$STEP_STATUS")" || die "no '$1' with '$2' in: $(<"$STEP_STATUS")"
}
not_reported() {
    if grep -P "^$1\t" "$STEP_STATUS"; then die "the step should not have reported a '$1'"; fi
}

exists() { [[ -e $1 ]] || die "missing: $1"; }
missing() { [[ ! -e $1 && ! -L $1 ]] || die "should not be there: $1"; }
has_content() { [[ $(cat "$1") == "$2" ]] || die "$1 holds '$(cat "$1")', expected '$2'"; }
is_equal() { [[ $1 == "$2" ]] || die "got '$1', expected '$2'"; }

# write <file> [content]: makes a file and its folders.
write() {
    mkdir -p "$(dirname "$1")"
    printf '%s\n' "${2-content}" >"$1"
}
