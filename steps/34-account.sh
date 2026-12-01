title="Account"

groups=(plugdev docker libvirt input)

run() {
    local group bash_path shell added=()

    for group in "${groups[@]}"; do
        if ! getent group "$group" >/dev/null; then
            sudo groupadd "$group"
            changed "made group $group"
        fi
        if ! id -nG "$USER" | tr ' ' '\n' | grep -qx "$group"; then
            sudo usermod -aG "$group" "$USER"
            added+=("$group")
            changed "added $USER to $group"
        fi
    done
    if ((${#added[@]})); then
        note "Log out and back in to use your new groups (${added[*]})"
    fi

    # The first of bash's usual paths that /etc/shells allows (PATH may find /usr/sbin/bash first).
    bash_path="$(grep -Fx -m1 -e /usr/bin/bash -e /bin/bash /etc/shells || true)"
    [[ -n $bash_path ]] || fail "neither /usr/bin/bash nor /bin/bash is in /etc/shells"
    shell="$(getent passwd "$USER" | cut -d: -f7)"
    if [[ $(readlink -f "$shell") != "$(readlink -f "$bash_path")" ]]; then
        sudo chsh --shell "$bash_path" "$USER"
        changed "login shell is now $bash_path"
    fi
    return 0
}
