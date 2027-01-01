title="Packages"
critical=1

repo_and_aur=(
    # Shell and CLI tools
    neovim kitty bat eza fzf fd ripgrep jq stow tealdeer fastfetch yazi lazygit lazydocker httpie
    lazysql systemctl-tui proton-pass-cli-bin gamemode zoxide mcfly tree-sitter-cli cargo-edit github-cli
    sax

    # System
    base-devel git openssh curl rsync pv gnupg wireguard-tools ufw trash-cli dtach jmtpfs cifs-utils
    croc zsa-udev

    # Media and files
    7zip imagemagick ffmpeg bc pastel xmlstarlet wl-clipboard wf-recorder wl-mirror
    pipewire-pulse wireplumber wiremix playerctl libnotify mpv yt-dlp

    # Apps
    firefox feh nvidia-container-toolkit pinta protonmail-bridge aerc w3m ripdrag spotify zsa-keymapp-bin
    discord steam winetricks bubblewrap teamspeak

    # Window manager and login
    niri rofi gnome-keyring gtk-layer-shell python python-gobject python-markdown-it-py quickshell
    webkit2gtk-4.1 grim slurp xdg-desktop-portal xdg-desktop-portal-gnome
    xdg-desktop-portal-termfilechooser-hunkyburrito-git xorg-xrandr xwayland-satellite hyprlock sddm
    qt6-5compat qt6-imageformats qt6-quick3d

    # Rebuilding quickshell when Qt moves ahead of it (its "built against Qt ..." warning)
    cli11 cmake ninja qt6-shadertools spirv-tools vulkan-headers wayland-protocols

    # Fonts
    ttf-jetbrains-mono-nerd ttf-cascadia-code-nerd otf-cormorant otf-monaspace-nerd otf-libertinus
    ttf-ibm-plex ttf-overpass otf-commit-mono-nerd

    # Development
    claude-code uv bun go bash-language-server shfmt typescript typescript-language-server
    vue-language-server vscode-css-languageserver vscode-html-languageserver
    vscode-json-languageserver cspell-lsp shellcheck python-pytest qt5-tools luarocks
    lua-language-server docker docker-buildx docker-compose clang rustup rust-analyzer codelldb-bin
    android-tools cargo-ndk sway wtype quickemu diesel-cli
    ruff stylua luacheck busted lua52-busted lua52-luacov biome cargo-nextest cargo-llvm-cov xorg-server-xvfb
    osv-scanner gitleaks geckodriver
)

desktop_only=(openrgb)
laptop_only=(blueman bluez bluez-utils upower)

yay_flags=(--noconfirm --needed --answerdiff None --answerclean None --answeredit None --removemake
    --cleanafter --sudoloop --color never)

install_yay() {
    local dir
    command -v yay >/dev/null && return 0
    say "Building yay"
    sudo pacman -S --needed --noconfirm git base-devel
    dir="$(mktemp -d)"
    git clone --depth 1 https://aur.archlinux.org/yay-bin.git "$dir"
    (cd "$dir" && makepkg -si --noconfirm)
    rm -rf "$dir"
    changed "installed yay"
}

# Steam and its 32-bit libraries come from multilib, which a plain Arch install leaves off.
enable_multilib() {
    grep -q '^\[multilib\]' /etc/pacman.conf && return 0
    grep -q '^#\[multilib\]' /etc/pacman.conf || fail "/etc/pacman.conf has no [multilib] section to turn on"
    sudo sed -i '/^#\[multilib\]/{s/^#//;n;s/^#//}' /etc/pacman.conf
    changed "enabled the multilib repo"
    FORCE_SYNC=1
}

# Sway is only there for the-sky's headless desktop tests: pacman leaves out its login-screen entry,
# so SDDM offers niri alone.
hide_sessions() {
    local entry=usr/share/wayland-sessions/sway.desktop
    if ! grep -q "^NoExtract *= *$entry\$" /etc/pacman.conf; then
        grep -q '^\[options\]' /etc/pacman.conf || fail "/etc/pacman.conf has no [options] section"
        sudo sed -i "/^\[options\]/a NoExtract = $entry" /etc/pacman.conf
        changed "pacman leaves out sway's login-screen entry"
    fi
    if [[ -e /$entry ]]; then
        sudo rm "/$entry"
        changed "removed sway from the login screen"
    fi
}

# AUR packages built with cargo need a default Rust toolchain, so rustup and Rust stable
# come before the other packages.
rust_default() {
    if ! command -v rustup >/dev/null; then
        say "Installing rustup"
        live yay -Syu "${yay_flags[@]}" rustup
        changed "installed rustup"
    fi
    rustup default >/dev/null 2>&1 && return 0
    say "Installing Rust stable"
    live rustup default stable
    changed "installed Rust stable"
}

# Steam needs a Vulkan driver. Left to yay, CachyOS answers with mesa-git, which conflicts with mesa;
# so when none is installed yet, the one for this machine's GPU is picked here.
vulkan_drivers() {
    local vendor vendors=''
    if [[ -z $(pacman -T vulkan-driver lib32-vulkan-driver) ]]; then
        return 0
    fi
    for vendor in /sys/class/drm/card*/device/vendor; do
        [[ -r $vendor ]] && vendors+=" $(<"$vendor")"
    done
    printf 'GPU vendors: %s\n' "${vendors:-none found}" >&2
    case $vendors in
        *0x10de*) printf '%s\n' nvidia-utils lib32-nvidia-utils ;;
        *0x1002*) printf '%s\n' vulkan-radeon lib32-vulkan-radeon ;;
        *0x8086*) printf '%s\n' vulkan-intel lib32-vulkan-intel ;;
        *) printf '%s\n' vulkan-swrast lib32-vulkan-swrast ;;
    esac
}

run() {
    local wanted missing still_missing drivers
    FORCE_SYNC=0

    install_yay
    enable_multilib
    hide_sessions
    rust_default

    mapfile -t drivers < <(vulkan_drivers)
    wanted=("${repo_and_aur[@]}" "${drivers[@]}")
    if [[ $MACHINE == desktop ]]; then
        wanted+=("${desktop_only[@]}")
    else
        wanted+=("${laptop_only[@]}")
    fi

    mapfile -t missing < <(pacman -T "${wanted[@]}" || true)
    printf 'missing: %s\n' "${missing[*]:-none}"

    if ((${#missing[@]} == 0 && !UPGRADE && !FORCE_SYNC)); then
        return 0
    fi

    # New packages always come with a full upgrade: Arch doesn't support partial upgrades.
    if ((${#missing[@]})); then
        say "Installing ${#missing[@]} packages, upgrading the rest"
    else
        say "Upgrading the system"
    fi
    live yay -Syu "${yay_flags[@]}" "${missing[@]}"

    mapfile -t still_missing < <(pacman -T "${wanted[@]}" || true)
    if ((${#still_missing[@]})); then
        fail "not installed after yay: ${still_missing[*]}"
    fi
    if ((${#missing[@]})); then
        changed "installed ${#missing[@]}: ${missing[*]}"
    fi
    ((UPGRADE)) && changed "upgraded the system"
    return 0
}
