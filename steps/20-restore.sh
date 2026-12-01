title="Restore home"

. "$REPO/lib/nas.sh"

# Never restored: secrets, which are set up one by one (knowledge-hub setup.md), and this repo.
restore_excludes=(
    /dotfiles/
    "/.claude-auth*"
    /.ssh/
    /.gnupg/
    /.password-store/
    /.local/share/keyrings/
    /.local/share/proton-pass-cli/
    /.local/share/protonmail/
    /.config/gh/
    "/projects/**/.env"
    "/projects/**/.env.*"
)

# Once per machine, and before backups are switched on: a machine replacing one under the same name
# would otherwise mirror its near-empty home over the backup it should restore from.
ask() {
    pref backup_restore >/dev/null && return 0
    if ui_confirm "Restore your home from a backup on the NAS (once)?" no; then
        pref_set backup_restore pending
    else
        pref_set backup_restore skipped
    fi
}

applies() {
    [[ $(pref backup_restore) == pending ]]
}

run() {
    local hosts host leave_out entry code excludes=()

    ensure_nas_key

    # A home mirror is any folder under the backups root with a .config dir in it.
    hosts="$(nas "ls -d $NAS_ROOT/*/.config" | sed "s|^$NAS_ROOT/||; s|/.config\$||")" \
        || fail "could not list $NAS_ROOT on the NAS"
    [[ -n $hosts ]] || fail "no home backups (folders with .config) in $NAS:$NAS_ROOT"
    mapfile -t hosts <<<"$hosts"

    terminal_begin "Pick the backup to restore"
    { set +x; } 2>/dev/null
    ui_choose "Restore from which machine's backup?" "${hosts[@]}" || {
        terminal_end
        fail "no backup picked"
    }
    host=$REPLY
    mapfile -t entries < <(nas "ls -A $NAS_ROOT/$host")
    ui_pick_many "Leave anything out?" "${entries[@]}" || {
        terminal_end
        fail "no answer to what to leave out"
    }
    leave_out=$REPLY
    set -x
    terminal_end

    while IFS= read -r entry; do
        [[ -n $entry ]] && excludes+=("--exclude=/$entry")
    done <<<"$leave_out"
    for entry in "${restore_excludes[@]}"; do
        excludes+=("--exclude=$entry")
    done

    say "Restoring $host's home (adds and overwrites, deletes nothing)"
    code=0
    live sudo rsync -aH --stats --info=name0,progress0 \
        --chown="$(id -un):$(id -gn)" \
        -e "ssh -i $NAS_KEY -o BatchMode=yes" \
        "${excludes[@]}" \
        "$NAS:$NAS_ROOT/$host/" "$HOME/" || code=$?
    # 23/24: some files could not be read or vanished on the NAS; the rest came back.
    if ((code != 0 && code != 23 && code != 24)); then
        fail "rsync from $NAS:$NAS_ROOT/$host/ exited $code"
    fi
    ((code)) && note "Restore: rsync exit $code, some files were not restored (listed in the 20-restore log)"

    # Leaving out .env* also left out tracked files like .env.example: put those back from git.
    for entry in "$HOME"/projects/*/; do
        [[ -d $entry/.git ]] || continue
        git -C "$entry" ls-files -dz | xargs -0 -r git -C "$entry" checkout --
    done

    pref_set backup_restore "$host $(date +%F)"
    changed "restored $host's home"
}
