title="Icons & wallpapers"

run() {
    local file before=$CHANGES icons="$HOME/.local/share/icons/hicolor"

    for file in "$REPO"/assets/icons/*.png; do
        put_user_file "$file" "$HOME/Pictures/icons/${file##*/}"
        put_user_file "$file" "$icons/256x256/apps/${file##*/}"
    done
    for file in "$REPO"/assets/wallpapers/*; do
        put_user_file "$file" "$HOME/Pictures/wallpapers/${file##*/}"
    done

    if [[ ! -f $HOME/Pictures/icons/nexusmods.png ]]; then
        curl -fLsS "https://www.google.com/s2/favicons?sz=256&domain=nexusmods.com" \
            -o "$HOME/Pictures/icons/nexusmods.png"
        changed "downloaded the Nexus Mods icon"
    fi

    if ((CHANGES > before)) && [[ -f $icons/index.theme ]]; then
        gtk-update-icon-cache -q "$icons" || true
    fi

    # The login screen shows the wallpaper the theme picker puts here.
    if [[ $(stat -c %U "/var/lib/dotfiles/sddm" 2>/dev/null) != "$USER" ]]; then
        sudo install -d -o root -g root -m 0755 /var/lib/dotfiles
        sudo install -d -o "$USER" -g "$(id -gn)" -m 0755 /var/lib/dotfiles/sddm
        changed "/var/lib/dotfiles/sddm"
    fi
    return 0
}
