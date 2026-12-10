title="Services"

run() {
    # The login screen starts at the next boot, not in the middle of this run.
    enable_unit --boot sddm.service
    # The sky's theme picker puts the login screen's wallpaper and face here.
    if [[ $(stat -c %U "/var/lib/dotfiles/sddm" 2>/dev/null) != "$USER" ]]; then
        sudo install -d -o root -g root -m 0755 /var/lib/dotfiles
        sudo install -d -o "$USER" -g "$(id -gn)" -m 0755 /var/lib/dotfiles/sddm
        changed "/var/lib/dotfiles/sddm"
    fi
    enable_unit docker.service ufw.service

    if [[ $MACHINE == laptop ]]; then
        enable_unit bluetooth.service
    fi

    systemctl --user is-system-running >/dev/null 2>&1 \
        || [[ $(systemctl --user is-system-running 2>&1) == degraded ]] \
        || fail "no systemd user manager (systemctl --user): log in on a terminal or the desktop, not su"
    systemctl --user daemon-reload
    enable_unit --user housekeeping.timer
    if [[ $MACHINE == desktop ]]; then
        enable_unit --user openrgb-server.service
    fi

    nvidia_docker
}

# Docker gets the NVIDIA runtime on machines with an NVIDIA driver loaded.
nvidia_docker() {
    [[ -e /proc/driver/nvidia/version ]] || return 0
    if sudo test -f /etc/docker/daemon.json \
        && sudo jq -e '.runtimes.nvidia' /etc/docker/daemon.json >/dev/null; then
        return 0
    fi
    sudo nvidia-ctk runtime configure --runtime=docker
    sudo systemctl restart docker.service
    changed "docker can use the NVIDIA GPU"
}
