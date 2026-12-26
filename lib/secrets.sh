# Folders in the home that hold private keys and logins: never backed up to the NAS (its mirror and the copy
# of that on the Storage Box are unencrypted) and never restored from an older mirror. They are set up one by
# one on a new machine (knowledge-hub setup.md).
home_secrets=(
    "/.claude-auth*" /.ssh /.gnupg /.password-store /.local/share/keyrings /.config/wireguard
    /.local/share/proton-pass-cli /.local/share/protonmail /.config/gh
)
