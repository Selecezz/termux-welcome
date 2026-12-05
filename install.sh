#!/usr/bin/env bash
# install.sh - Install welcome.sh and matching PS1 prompt for Termux

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SOURCE_SCRIPT="${SCRIPT_DIR}/welcome.sh"
TARGET_SCRIPT="${HOME}/welcome.sh"
BASHRC="${HOME}/.bashrc"

MARKER_START="# >>> termux-welcome >>>"
MARKER_END="# <<< termux-welcome <<<"

if [[ ! -f "$SOURCE_SCRIPT" ]]; then
    echo "Error: welcome.sh not found in ${SCRIPT_DIR}" >&2
    exit 1
fi

chmod +x "$SOURCE_SCRIPT"

if [[ "$SOURCE_SCRIPT" != "$TARGET_SCRIPT" ]]; then
    ln -sf "$SOURCE_SCRIPT" "$TARGET_SCRIPT"
    echo "Linked ${TARGET_SCRIPT} -> ${SOURCE_SCRIPT}"
fi

[[ -f "$BASHRC" ]] || touch "$BASHRC"

if grep -qF "$MARKER_START" "$BASHRC" || grep -qF "welcome.sh" "$BASHRC"; then
    echo "Startup hook already present in ${BASHRC} (skipping)."
else
    PS1_EXPORT="$(bash "$SOURCE_SCRIPT" --ps1)"
    cat >> "$BASHRC" <<EOF

${MARKER_START}
if [[ \$- == *i* ]]; then
    clear && bash ~/welcome.sh
    ${PS1_EXPORT}
fi
${MARKER_END}
EOF
    echo "Added startup welcome and custom PS1 to ${BASHRC}"
fi

if [[ ! -f "${HOME}/.hushlogin" ]]; then
    touch "${HOME}/.hushlogin"
    echo "Created ~/.hushlogin to hide default Termux MOTD"
fi

echo ""
echo "Done! Previewing dashboard:"
bash "$TARGET_SCRIPT"
echo "Run 'source ~/.bashrc' (or restart Termux) to activate the new prompt."
