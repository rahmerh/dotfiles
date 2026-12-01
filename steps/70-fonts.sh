title="Fonts"

# Fonts not packaged for Arch, shipped in assets/fonts/<family>/ with their licences. System-wide,
# so the SDDM login screen can use them too.
run() {
    local file rel before=$CHANGES
    while IFS= read -r -d '' file; do
        rel=${file#"$REPO"/assets/fonts/}
        put_file "$file" "/usr/local/share/fonts/$rel"
    done < <(find "$REPO/assets/fonts" -type f \( -name '*.ttf' -o -name '*.otf' \) -print0 | sort -z)

    if ((CHANGES > before)); then
        say "Refreshing the font cache"
        sudo fc-cache -f /usr/local/share/fonts
    fi
    return 0
}
