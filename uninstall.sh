#!/usr/bin/env bash
# Uninstaller for termux-welcome

set -euo pipefail

INSTALL_BIN="${PREFIX:-$HOME/.local}/bin/termux-welcome"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/termux-welcome"
PURGE="false"

for arg in "$@"; do
    case "$arg" in
        --purge) PURGE="true" ;;
        -h|--help)
            echo "Usage: ./uninstall.sh [--purge]"
            echo "  --purge   Also remove ~/.config/termux-welcome"
            exit 0
            ;;
    esac
done

remove_hook() {
    local rc_file="$1"
    [[ -f "$rc_file" ]] || return 0
    if grep -qF "# >>> termux-welcome >>>" "$rc_file"; then
        local tmp
        tmp=$(mktemp)
        awk '
            /# >>> termux-welcome >>>/ { skip=1; next }
            /# <<< termux-welcome <<</ { skip=0; next }
            !skip { print }
        ' "$rc_file" > "$tmp"
        mv "$tmp" "$rc_file"
        echo "Removed startup hook from ${rc_file}"
    fi
}

if [[ -L "$INSTALL_BIN" || -f "$INSTALL_BIN" ]]; then
    rm -f "$INSTALL_BIN"
    echo "Removed ${INSTALL_BIN}"
fi

remove_hook "$HOME/.bashrc"
remove_hook "$HOME/.zshrc"

if [[ "$PURGE" == "true" && -d "$CONFIG_DIR" ]]; then
    rm -rf "$CONFIG_DIR"
    echo "Removed ${CONFIG_DIR}"
fi

echo "Uninstalled termux-welcome."
