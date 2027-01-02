title="Firefox"

. "$REPO/lib/nas.sh"

# Extensions, installed by policy for every profile (addons.mozilla.org slug = extension id).
extensions=(
    sponsorblock=sponsorBlocker@ajay.app
    "return-youtube-dislikes={762f9885-5a13-4abd-9c77-433dcd38b8fd}"
    control-panel-for-youtube=control-panel-for-youtube@jbscript.dev
    proton-pass=78272b6fa58f4a1abaac99321d503a20@proton.me
    adnauseam=adnauseam@rednoise.org
)

# Preferences written to the profile's user.js.
user_prefs=(
    'browser.toolbars.bookmarks.visibility="never"'
    'toolkit.legacyUserProfileCustomizations.stylesheets=true'
    'widget.use-xdg-desktop-portal.file-picker=1'
    'widget.gtk.rounded-bottom-corners.enabled=false'
    'sidebar.revamp=false'
    'browser.urlbar.placeholderName="DuckDuckGo"'
    'browser.urlbar.placeholderName.private="DuckDuckGo"'
    'browser.search.defaultenginename="DuckDuckGo"'
    'browser.search.order.1="DuckDuckGo"'
    'browser.search.privateDefault="DuckDuckGo"'
    'browser.startup.page=1'
    'browser.sessionstore.resume_from_crash=false'
    'signon.rememberSignons=false'
    'signon.autofillForms=false'
    'signon.generation.enabled=false'
    'browser.formfill.enable=false'
    'extensions.formautofill.addresses.enabled=false'
    'extensions.formautofill.creditCards.enabled=false'
    'browser.uiCustomization.state="{\"placements\":{\"widget-overflow-fixed-list\":[\"home-button\",\"bookmarks-menu-button\",\"history-panelmenu\",\"downloads-button\",\"preferences-button\"],\"unified-extensions-area\":[\"adnauseam_rednoise_org-browser-action\",\"ublock0_raymondhill_net-browser-action\",\"sponsorblocker_ajay_app-browser-action\",\"control-panel-for-youtube_jbscript_dev-browser-action\",\"_762f9885-5a13-4abd-9c77-433dcd38b8fd_-browser-action\"],\"nav-bar\":[\"back-button\",\"forward-button\",\"vertical-spacer\",\"urlbar-container\",\"unified-extensions-button\",\"78272b6fa58f4a1abaac99321d503a20_proton_me-browser-action\",\"reset-pbm-toolbar-button\"],\"toolbar-menubar\":[\"menubar-items\"],\"TabsToolbar\":[\"tabbrowser-tabs\",\"new-tab-button\",\"alltabs-button\"],\"vertical-tabs\":[],\"PersonalToolbar\":[\"personal-bookmarks\"]},\"seen\":[\"developer-button\",\"screenshot-button\",\"control-panel-for-youtube_jbscript_dev-browser-action\",\"78272b6fa58f4a1abaac99321d503a20_proton_me-browser-action\",\"_762f9885-5a13-4abd-9c77-433dcd38b8fd_-browser-action\",\"sponsorblocker_ajay_app-browser-action\",\"ublock0_raymondhill_net-browser-action\",\"reset-pbm-toolbar-button\",\"adnauseam_rednoise_org-browser-action\"],\"dirtyAreaCache\":[\"nav-bar\",\"vertical-tabs\",\"unified-extensions-area\",\"TabsToolbar\",\"toolbar-menubar\",\"PersonalToolbar\"],\"currentVersion\":24,\"newElementCount\":4}"'
)

# Velo, the user's own one-line theme: a private repo on the NAS, also the project's working copy.
velo_repo="$NAS:$NAS_ROOT/git/velo.git"
velo_dir="$HOME/projects/velo"

ask() {
    pref firefox_homepage_url >/dev/null && return 0
    ui_input "Firefox home page" "about:home" || return 1
    pref_set firefox_homepage_url "${REPLY:-about:home}"
}

policies() {
    local homepage=$1 file entry settings='{}'
    for entry in "${extensions[@]}"; do
        settings="$(jq --arg id "${entry#*=}" --arg slug "${entry%%=*}" \
            '.[$id] = {installation_mode: "normal_installed",
                install_url: "https://addons.mozilla.org/firefox/downloads/latest/\($slug)/latest.xpi"}' \
            <<<"$settings")"
    done
    file="$(mktemp)"
    jq -n --arg homepage "$homepage" --argjson extensions "$settings" '{
        policies: {
            SearchEngines: {Default: "DuckDuckGo"},
            Homepage: {URL: $homepage, Locked: false, StartPage: "homepage"},
            ExtensionSettings: $extensions,
            OfferToSaveLogins: false,
            OfferToSaveLoginsDefault: false,
            PasswordManagerEnabled: false,
            DisableFormHistory: true,
            AutofillAddressEnabled: false,
            AutofillCreditCardEnabled: false
        }
    }' >"$file"
    put_file "$file" /etc/firefox/policies/policies.json
    rm -f "$file"
}

# The profile Firefox starts with: installs.ini's default, else profiles.ini's, else the only one.
profile_dir() {
    local base path
    for base in "$HOME/.config/mozilla/firefox" "$HOME/.mozilla/firefox"; do
        [[ -d $base ]] || continue
        path="$(sed -n 's/^Default=//p' "$base/installs.ini" 2>/dev/null | head -n1)"
        if [[ -z $path ]]; then
            path="$(awk -F= '/^\[/{p=""} /^Path=/{p=$2} /^Default=1/{print p; exit}' "$base/profiles.ini" 2>/dev/null)"
        fi
        if [[ -z $path ]]; then
            path="$(find "$base" -mindepth 2 -maxdepth 2 -name prefs.js -printf '%h\n' | head -n1)"
            path=${path#"$base"/}
        fi
        if [[ -n $path ]]; then
            [[ $path == /* ]] || path="$base/$path"
            [[ -d $path ]] && printf '%s' "$path" && return 0
        fi
    done
    return 1
}

theme() {
    local profile=$1 out
    if [[ ! -d $velo_dir/.git ]]; then
        if ! GIT_SSH_COMMAND="ssh -o BatchMode=yes -o ConnectTimeout=10" clone "$velo_repo" "$velo_dir"; then
            note "Velo theme not installed: no SSH access to the NAS yet; run ./apply again once there is"
            return 0
        fi
    fi
    out="$(rsync -ain --delete "$velo_dir/chrome/" "$profile/chrome/")"
    printf '%s\n' "$out"
    if [[ -n $out ]]; then
        say "Installing the Velo theme"
        "$velo_dir/install.sh" "$profile"
        changed "Velo theme in the profile"
    fi
    check_theme
}

# Once per Firefox version: Velo's screenshots against the approved ones, so an update that breaks
# the theme shows up.
check_theme() {
    local version out code=0
    version="$(firefox --version)"
    stamp_matches velo-check "$version" && return 0
    say "Checking the Velo theme on $version"
    out="$("$velo_dir/test/check.sh" 2>&1)" || code=$?
    printf '%s\n' "$out"
    case $code in
        0) stamp_set velo-check "$version" ;;
        1) note "Velo looks different on $version: ~/projects/velo/test/check.sh shows where (diff pictures in ~/projects/velo/.shots/check)" ;;
        # 2: a screenshot failed, so there may be no diff pictures.
        *) note "Velo not fully checked on $version, a screenshot failed: ~/projects/velo/test/check.sh shows why" ;;
    esac
}

run() {
    local homepage profile file entry
    homepage="$(pref firefox_homepage_url)"

    policies "$homepage"

    if ! profile="$(profile_dir)"; then
        note "Open Firefox once, then run ./apply again for its settings and theme"
        return 0
    fi
    printf 'profile: %s\n' "$profile"

    file="$(mktemp)"
    {
        printf '// Written by ~/dotfiles (steps/60-firefox.sh); changes here are overwritten.\n'
        for entry in "${user_prefs[@]}"; do
            printf 'user_pref("%s", %s);\n' "${entry%%=*}" "${entry#*=}"
        done
        printf 'user_pref("browser.startup.homepage", %s);\n' "$(jq -Rn --arg v "$homepage" '$v')"
    } >"$file"
    put_user_file "$file" "$profile/user.js"
    rm -f "$file"

    theme "$profile"
}
