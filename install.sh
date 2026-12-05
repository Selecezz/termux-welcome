#!/usr/bin/env bash
# Installer for termux-welcome

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN_SOURCE="${REPO_DIR}/bin/termux-welcome"
INSTALL_BIN_DIR="${PREFIX:-$HOME/.local}/bin"
INSTALL_BIN="${INSTALL_BIN_DIR}/termux-welcome"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/termux-welcome"
CONFIG_FILE="${CONFIG_DIR}/config.conf"
EXAMPLE_CONFIG="${REPO_DIR}/config.example.conf"

AUTO_YES="false"
SILENCE_MOTD="true"

usage() {
    cat <<EOF
Install termux-welcome

Usage: ./install.sh [OPTIONS]

Options:
  -y, --yes         Non-interactive install
      --keep-motd   Do not create ~/.hushlogin to silence default Termux MOTD
  -h, --help        Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -y|--yes)
            AUTO_YES="true"
            shift
            ;;
        --keep-motd)
            SILENCE_MOTD="false"
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Unknown option: $1" >&2
            usage >&2
            exit 1
            ;;
    esac
done

chmod +x "$BIN_SOURCE"
mkdir -p "$INSTALL_BIN_DIR" "$CONFIG_DIR"

ln -sf "$BIN_SOURCE" "$INSTALL_BIN"
echo "Linked ${INSTALL_BIN} -> ${BIN_SOURCE}"

if [[ ! -f "$CONFIG_FILE" ]]; then
    cp "$EXAMPLE_CONFIG" "$CONFIG_FILE"
    echo "Created config at ${CONFIG_FILE}"
else
    echo "Keeping existing config at ${CONFIG_FILE}"
fi

add_shell_hook() {
    local rc_file="$1"
    local marker_start="# >>> termux-welcome >>>"
    local marker_end="# <<< termux-welcome <<<"

    [[ -f "$rc_file" ]] || touch "$rc_file"

    if grep -qF "$marker_start" "$rc_file"; then
        echo "Startup hook already present in ${rc_file}"
        return 0
    fi

    cat >> "$rc_file" <<EOF

${marker_start}
if [[ \$- == *i* ]] && command -v termux-welcome >/dev/null 2>&1; then
    termux-welcome
fi
${marker_end}
EOF
    echo "Added startup hook to ${rc_file}"
}

add_shell_hook "$HOME/.bashrc"
if [[ -f "$HOME/.zshrc" ]]; then
    add_shell_hook "$HOME/.zshrc"
fi

if [[ "$SILENCE_MOTD" == "true" && ! -f "$HOME/.hushlogin" ]]; then
    touch "$HOME/.hushlogin"
    echo "Created ~/.hushlogin to silence default Termux MOTD"
fi

echo ""
echo "Installation complete! Run 'termux-welcome' to preview."
