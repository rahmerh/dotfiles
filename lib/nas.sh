# The NAS that holds each machine's home backup, reached as root with a key of its own.

NAS="bas@192.168.178.81"
NAS_ROOT="/volume1/backups/bas"
NAS_KEY="/root/.ssh/backup-system"

nas() {
    sudo ssh -i "$NAS_KEY" -o BatchMode=yes -o ConnectTimeout=8 "$NAS" "$@"
}

# Makes the backup key and gets the NAS to accept it, asking for the NAS password once if needed.
ensure_nas_key() {
    local out

    if ! sudo test -f "$NAS_KEY"; then
        sudo install -d -o root -g root -m 0700 /root/.ssh
        sudo ssh-keygen -q -t ed25519 -a 64 -N "" -C "backup-system@$HOSTNAME" -f "$NAS_KEY"
        changed "made the backup key $NAS_KEY"
    fi

    out="$(nas true 2>&1)" && return 0
    printf 'NAS check: %s\n' "$out"
    case $out in
        *"timed out"* | *"No route"* | *"Network is unreachable"* | *"Connection refused"*)
            fail "can't reach the NAS at ${NAS#*@}: ${out##*: }"
            ;;
    esac

    terminal_begin "Let the NAS accept this machine's backup key (asks for the NAS password)"
    on_terminal sudo ssh-copy-id -i "$NAS_KEY.pub" "$NAS" || {
        terminal_end
        fail "ssh-copy-id to $NAS failed (session in the log)"
    }
    terminal_end

    out="$(nas true 2>&1)" || fail "the NAS still refuses the backup key: $out"
    changed "the NAS accepts the backup key"
}
