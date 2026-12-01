title="Toolchains"

# Cargo tools that Arch doesn't package.
cargo_tools=(gpu-usage-waybar sax reel-tui)
cargo_git_tools=(tuxedo=https://github.com/webstonehq/tuxedo)

python_versions=(3.12 3.13)

# SubtitleEdit's converter, for reel-tui (needs 5.1.0+). Not packaged, so from its release.
seconv_version=5.1.0

rust_toolchains() {
    local toolchains installed
    toolchains="$(rustup toolchain list)"
    if [[ $toolchains != *stable* ]]; then
        say "Installing Rust stable"
        live rustup default stable
        changed "installed Rust stable"
    fi
    if [[ $toolchains != *nightly* ]]; then
        say "Installing Rust nightly"
        live rustup toolchain install nightly --profile minimal
        changed "installed Rust nightly"
    fi

    installed="$(rustup component list --installed --toolchain stable)"
    if [[ $installed != *rustfmt* || $installed != *clippy* ]]; then
        rustup component add rustfmt clippy --toolchain stable
        changed "added rustfmt and clippy"
    fi
    installed="$(rustup component list --installed --toolchain nightly)"
    if [[ $installed != *llvm-tools* ]]; then
        rustup component add llvm-tools --toolchain nightly
        changed "added llvm-tools to nightly"
    fi

    if ((UPGRADE)); then
        say "Updating Rust"
        live rustup update
    fi
}

cargo_installs() {
    local installed before after tool name url
    installed="$(cargo install --list)"
    before=$installed

    for tool in "${cargo_tools[@]}"; do
        if ((UPGRADE)) || ! grep -q "^$tool v" <<<"$installed"; then
            say "cargo install $tool"
            live cargo install --locked "$tool"
        fi
    done
    for tool in "${cargo_git_tools[@]}"; do
        name=${tool%%=*}
        url=${tool#*=}
        if ((UPGRADE)) || ! grep -q "^$name v" <<<"$installed"; then
            say "cargo install $name (git)"
            live cargo install --locked --git "$url" "$name"
        fi
    done

    after="$(cargo install --list)"
    while IFS= read -r line; do
        if [[ $line == [a-z]* ]]; then changed "cargo: ${line%:}"; fi
    done < <(diff <(grep -v '^ ' <<<"$before") <(grep -v '^ ' <<<"$after") | sed -n 's/^> //p')
}

python_versions_install() {
    local out
    say "Python ${python_versions[*]} (uv)"
    out="$(uv python install "${python_versions[@]}" 2>&1)"
    printf '%s\n' "$out"
    if [[ $out == *Installed* ]]; then
        changed "uv: installed Python ${python_versions[*]}"
    fi
}

install_seconv() {
    local dir="$HOME/.local/share/seconv"
    if [[ $(cat "$dir/.version" 2>/dev/null) != "$seconv_version" ]]; then
        say "Downloading seconv $seconv_version"
        rm -rf "$dir"
        mkdir -p "$dir"
        curl -fsSL "https://github.com/SubtitleEdit/subtitleedit/releases/download/v$seconv_version/SeConv-Linux-x64.tar.gz" \
            | tar xz -C "$dir"
        printf '%s' "$seconv_version" >"$dir/.version"
        changed "installed seconv $seconv_version"
    fi
    link "$dir/seconv" "$HOME/.local/bin/seconv"
}

run() {
    rust_toolchains
    cargo_installs
    python_versions_install
    install_seconv
}
