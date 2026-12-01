# Answers to setup questions, kept in $REPO/.prefs (git-ignored) as key=value lines.
# A value runs to the end of its line and holds no newlines.

PREFS_FILE="$REPO/.prefs"

# pref <key>: prints the value; fails when the key is unset.
pref() {
    local line

    [[ -f $PREFS_FILE ]] || return 1
    while IFS= read -r line; do
        if [[ $line == "$1="* ]]; then
            printf '%s' "${line#*=}"
            return 0
        fi
    done <"$PREFS_FILE"
    return 1
}

# pref_set <key> <value>
pref_set() {
    local tmp line

    tmp="$(mktemp "$PREFS_FILE.XXXXXX")"
    if [[ -f $PREFS_FILE ]]; then
        while IFS= read -r line; do
            [[ $line == "$1="* ]] || printf '%s\n' "$line"
        done <"$PREFS_FILE" >"$tmp"
    fi
    printf '%s=%s\n' "$1" "${2//$'\n'/ }" >>"$tmp"
    mv -f "$tmp" "$PREFS_FILE"
}
