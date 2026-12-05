#!/usr/bin/env bash
# install.sh - Install chafa, welcome.sh, auto-update hook, update-welcome alias, and red/cyan PS1 for Termux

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

# Install chafa in Termux for 24-bit TrueColor avatar rendering
if ! command -v chafa >/dev/null 2>&1; then
    if command -v pkg >/dev/null 2>&1; then
        echo "Installing chafa for TrueColor avatar rendering..."
        pkg install -y chafa
    else
        echo "Warning: 'pkg' not found; install 'chafa' manually for TrueColor avatar rendering." >&2
    fi
else
    echo "chafa already installed ($(chafa --version 2>/dev/null | head -n 1))."
fi

chmod +x "$SOURCE_SCRIPT"

if [[ "$SOURCE_SCRIPT" != "$TARGET_SCRIPT" ]]; then
    ln -sf "$SOURCE_SCRIPT" "$TARGET_SCRIPT"
    echo "Linked ${TARGET_SCRIPT} -> ${SOURCE_SCRIPT}"
fi

[[ -f "$BASHRC" ]] || touch "$BASHRC"

REPO_EXPR="${SCRIPT_DIR}"
if [[ "$SCRIPT_DIR" == "${HOME}/termux-welcome" ]]; then
    REPO_EXPR="~/termux-welcome"
fi

HOOK_BLOCK=$(cat <<EOF
${MARKER_START}
alias update-welcome='git -C ${REPO_EXPR} pull && source ~/.bashrc'
if [[ \$- == *i* ]]; then
    ( (GIT_TERMINAL_PROMPT=0 flock -n ${REPO_EXPR}/.git/.welcome-sync.lock timeout 3 git -C ${REPO_EXPR} pull --ff-only --quiet || true) </dev/null >/dev/null 2>&1 & )
    clear && WELCOME_NO_AUTO_UPDATE=1 bash ~/welcome.sh
    eval "\$(bash ~/welcome.sh --ps1)"
fi
${MARKER_END}
EOF
)

if grep -qF "$MARKER_START" "$BASHRC"; then
    tmp_bashrc="$(mktemp)"
    awk -v start="$MARKER_START" -v end="$MARKER_END" '
        $0 == start { skip=1; next }
        $0 == end   { skip=0; next }
        !skip       { print }
    ' "$BASHRC" > "$tmp_bashrc"
    awk 'NF { p=NR } { lines[NR]=$0 } END { for (i=1; i<=p; i++) print lines[i] }' "$tmp_bashrc" > "${tmp_bashrc}.clean"
    mv "${tmp_bashrc}.clean" "$BASHRC"
    rm -f "$tmp_bashrc"
    printf '\n%s\n' "$HOOK_BLOCK" >> "$BASHRC"
    echo "Updated termux-welcome hook, auto-sync, update-welcome alias, and PS1 in ${BASHRC}"
else
    printf '\n%s\n' "$HOOK_BLOCK" >> "$BASHRC"
    echo "Added termux-welcome hook, auto-sync, update-welcome alias, and PS1 to ${BASHRC}"
fi

if [[ ! -f "${HOME}/.hushlogin" ]]; then
    touch "${HOME}/.hushlogin"
    echo "Created ~/.hushlogin to hide default Termux MOTD"
fi

echo ""
echo "Done! Previewing dashboard:"
WELCOME_NO_AUTO_UPDATE=1 bash "$TARGET_SCRIPT"
echo "Run 'source ~/.bashrc' (or restart Termux) to activate the new prompt and 'update-welcome' alias."
