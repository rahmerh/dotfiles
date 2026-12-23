title="Dotfiles"
critical=1

# Links every file in home/ into $HOME (GNU Stow, one link per file, never whole folders).
# Python caches (kitty compiles its tab_bar.py inside the repo) are left out.
run() {
    local package="$REPO/home" file target rel dir links=0 line out

    # A folder linked whole into the repo (made before --no-folding) becomes a real folder first: through it,
    # every target would be the repo's own file, and removing it below would delete that file from the repo.
    while IFS= read -r -d '' dir; do
        rel=${dir#"$package"/}
        target="$HOME/$rel"
        if [[ -L $target && $(realpath "$target") == "$(realpath "$dir")" ]]; then
            printf 'unfolding %s -> %s\n' "$target" "$(readlink "$target")"
            rm -f "$target"
            mkdir "$target"
        fi
    done < <(find "$package" -mindepth 1 -name __pycache__ -prune -o -type d -print0)

    # Real files and foreign links where a link belongs are removed first; the log keeps how a
    # replaced file differed, so nothing is lost without a trace.
    while IFS= read -r -d '' file; do
        rel=${file#"$package"/}
        target="$HOME/$rel"
        # Never the repo's own file, reached some other way than stow's link.
        if [[ ! -L $target && -e $target && $(realpath "$target") == "$(realpath "$file")" ]]; then
            fail "$target is home/$rel itself (through a linked folder); not removing it"
        fi
        # Only stow's own links (relative ones) are left; stow refuses any other link, even to the same file.
        [[ -L $target && $(readlink "$target") != /* && $target -ef $file ]] && continue
        if [[ -L $target ]]; then
            printf 'replacing link %s -> %s\n' "$target" "$(readlink "$target")"
            rm -f "$target"
        elif [[ -f $target ]]; then
            printf 'replacing file %s; it differed from the repo by:\n' "$target"
            diff -u "$target" "$file" || true
            rm -f "$target"
        elif [[ -e $target ]]; then
            fail "$target is a $(stat -c %F "$target"), where home/$rel needs a link"
        fi
    done < <(find "$package" -name __pycache__ -prune -o -type f -print0)

    out="$(stow --dir="$REPO" --target="$HOME" --no-folding --ignore=__pycache__ --verbose=1 home 2>&1)" \
        || fail "stow linked nothing: $(grep -v '^LINK:' <<<"$out")"
    while IFS= read -r line; do
        printf '%s\n' "$line"
        if [[ $line == LINK:* ]]; then links=$((links + 1)); fi
    done <<<"$out"
    if ((links)); then changed "linked $links files"; fi

    # Links left behind by files that left the repo.
    while IFS= read -r -d '' dir; do
        rel=${dir#"$package"}
        [[ -d $HOME$rel ]] || continue
        while IFS= read -r -d '' file; do
            rm -f "$file"
            changed "removed stale link ${file/#$HOME/\~}"
        done < <(find "$HOME$rel" -maxdepth 1 -xtype l -lname "*${REPO##*/}/home/*" -print0)
    done < <(find "$package" -name __pycache__ -prune -o -type d -print0)

    yazi_plugins
}

# Yazi's plugins and flavours, from ~/.config/yazi/package.toml.
yazi_plugins() {
    local hash
    hash="$(sha256sum "$HOME/.config/yazi/package.toml")"
    if stamp_matches yazi-packages "$hash" && [[ -d $HOME/.config/yazi/plugins ]]; then
        return 0
    fi
    say "Installing yazi plugins"
    live ya pkg install
    stamp_set yazi-packages "$hash"
    changed "installed yazi plugins"
}
