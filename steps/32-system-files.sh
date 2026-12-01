title="System files"
critical=1

# Copies every file under system/<group>/ to the same path under /, owned by root, keeping its mode.
run() {
    local file dst mode before units=0 sysctl=() group
    while IFS= read -r -d '' file; do
        dst="/${file#"$REPO"/system/*/}"
        mode="$(stat -c %a "$file")"
        before=$CHANGES
        put_file "$file" "$dst" "0$mode"
        if ((CHANGES > before)); then
            case $dst in
                /etc/systemd/system/*) units=1 ;;
                /etc/sysctl.d/*) sysctl+=("$dst") ;;
            esac
        fi
    done < <(find "$REPO/system" -type f -print0 | sort -z)

    if ((units)); then
        sudo systemctl daemon-reload
    fi
    for file in "${sysctl[@]}"; do
        if ! sudo sysctl --load="$file"; then
            note "Reboot to apply ${file##*/} (sysctl could not load it now, see the log)"
        fi
    done
    return 0
}
