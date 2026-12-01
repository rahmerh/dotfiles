title="Backups"

. "$REPO/lib/nas.sh"

# Each machine mirrors into its own folder: the backup runs with --delete, so two machines sharing
# one folder would wipe each other's backup.
# Left out: caches, things that come back by themselves (projects from git, Steam games, toolchains)
# and secrets.
backup_excludes=(
    /.cache /.local/share/Trash /projects /.local/share/Steam /.claude-auth /.rustup/toolchains
    /.dotnet/tools /.nuget/packages /.local/share/imagegen/models /.config/.android/avd /Android/Sdk
    /.local/wine/packages /.local/share/PrismLauncher/assets /.local/share/PrismLauncher/libraries
    /.local/share/PrismLauncher/java /.config/chromium-headless /.local/share/protonmail
    /.local/share/proton-pass-cli /.config/gh "/.claude/projects/*/*.jsonl"
    "/.claude/projects/*/*-*-*-*-*/" /.wine
)

ask() {
    pref backup_system_enabled >/dev/null && return 0
    if ui_confirm "Back this machine up to the NAS every day?"; then
        pref_set backup_system_enabled true
    else
        pref_set backup_system_enabled false
    fi
}

applies() {
    [[ $(pref backup_system_enabled) == true ]]
}

run() {
    local config excludes

    if [[ $(pref backup_restore) == pending ]]; then
        fail "the restore from the NAS hasn't finished; backing up now would overwrite it"
    fi

    ensure_nas_key

    printf -v excludes '%s:' "${backup_excludes[@]}"
    config="$(mktemp)"
    {
        printf 'DESTINATION=%q\n' "$NAS:$NAS_ROOT/$HOSTNAME"
        printf 'BACKUP_DIRS=%q\n' "$HOME/"
        printf 'SSH_KEY_FILE=%q\n' "$NAS_KEY"
        printf 'EXCLUDES=%q\n' "${excludes%:}"
    } >"$config"
    put_file "$config" /var/lib/backup-system/config 0600
    rm -f "$config"

    enable_unit backup-system.timer
    enable_unit --user backup-system-notify.path
}
