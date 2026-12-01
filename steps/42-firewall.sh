title="Firewall"

# ufw: nothing comes in, everything goes out, nothing is routed.
run() {
    local status
    status="$(sudo ufw status verbose)"
    printf '%s\n' "$status"

    if ! grep -qx 'Default: deny (incoming), allow (outgoing), deny (routed)' <<<"$status"; then
        sudo ufw default deny incoming
        sudo ufw default allow outgoing
        sudo ufw default deny routed
        changed "ufw defaults: deny in, allow out, deny routed"
    fi
    if ! grep -qx 'Logging: on (low)' <<<"$status"; then
        sudo ufw logging low
        changed "ufw logging low"
    fi
    if ! grep -qx 'Status: active' <<<"$status"; then
        sudo ufw --force enable
        changed "firewall on"
    fi
    return 0
}
