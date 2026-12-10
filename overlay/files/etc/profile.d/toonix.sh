# Toonix shell niceties (bash only)
[ -n "${BASH_VERSION:-}" ] || return 0

# Re-run the previous command with sudo. Politely.
sorry() {
    local last
    last=$(fc -ln -1 -1 2>/dev/null) || return 1
    last="${last#"${last%%[![:space:]]*}"}"
    [ -n "$last" ] || return 1
    echo "sudo $last"
    sudo bash -c "$last"
}
