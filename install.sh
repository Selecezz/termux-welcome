#!/usr/bin/env bash
# install.sh - Cross-platform installer for welcome (Termux, Linux Ubuntu/Debian/Arch, macOS; Bash & Zsh)

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SOURCE_SCRIPT="${SCRIPT_DIR}/welcome.sh"
COMPAT_SCRIPT="${HOME}/welcome.sh"

MARKER_START="# >>> termux-welcome >>>"
MARKER_END="# <<< termux-welcome <<<"

if [[ ! -f "$SOURCE_SCRIPT" ]]; then
    echo "Error: welcome.sh not found in ${SCRIPT_DIR}" >&2
    exit 1
fi

run_as_root() {
    if [[ "$(id -u 2>/dev/null || echo 1)" == "0" ]]; then
        "$@"
    elif command -v sudo >/dev/null 2>&1; then
        sudo "$@"
    else
        return 1
    fi
}

install_chafa() {
    if [[ -n "${WELCOME_SKIP_PKG_INSTALL:-}" ]]; then
        return 0
    fi
    if command -v chafa >/dev/null 2>&1; then
        local chafa_ver=""
        chafa_ver="$(chafa --version 2>/dev/null || true)"
        echo "chafa already installed (${chafa_ver%%$'\n'*})."
        return 0
    fi

    echo "Installing chafa for 24-bit TrueColor avatar rendering..."
    if [[ -n "${TERMUX_VERSION:-}" || "${PREFIX:-}" == *com.termux* ]] && command -v pkg >/dev/null 2>&1; then
        pkg install -y chafa || echo "Warning: chafa install failed; falling back to built-in pixel avatar." >&2
    elif command -v apt-get >/dev/null 2>&1; then
        (run_as_root apt-get update && run_as_root apt-get install -y chafa) \
            || echo "Warning: apt-get install chafa failed; falling back to built-in pixel avatar." >&2
    elif command -v pacman >/dev/null 2>&1; then
        run_as_root pacman -S --noconfirm chafa \
            || echo "Warning: pacman install chafa failed; falling back to built-in pixel avatar." >&2
    elif command -v brew >/dev/null 2>&1; then
        brew install chafa \
            || echo "Warning: brew install chafa failed; falling back to built-in pixel avatar." >&2
    else
        echo "Warning: no supported package manager (pkg/apt/pacman/brew) found; using built-in pixel avatar." >&2
    fi
}

select_bin_dir() {
    if [[ -n "${WELCOME_BIN_DIR:-}" ]]; then
        mkdir -p "$WELCOME_BIN_DIR"
        printf '%s' "$WELCOME_BIN_DIR"
        return 0
    fi
    if [[ -n "${PREFIX:-}" && -d "${PREFIX}/bin" && -w "${PREFIX}/bin" ]]; then
        printf '%s' "${PREFIX}/bin"
        return 0
    fi
    if [[ -d "/usr/local/bin" && -w "/usr/local/bin" ]]; then
        printf '%s' "/usr/local/bin"
        return 0
    fi
    mkdir -p "${HOME}/.local/bin"
    printf '%s' "${HOME}/.local/bin"
}

build_hook_block() {
    local shell_type="$1"
    local rc_display="$2"
    local add_local_path="$3"

    local path_line=""
    if [[ "$add_local_path" == "1" ]]; then
        path_line='case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) export PATH="$HOME/.local/bin:$PATH" ;; esac'
    fi

    printf '%s\n' "$MARKER_START"
    if [[ -n "$path_line" ]]; then
        printf '%s\n' "$path_line"
    fi
    cat <<EOF
alias update-welcome='welcome --update && source ${rc_display}'
welcome() {
    WELCOME_WRAPPER_ACTIVE=1 command welcome "\$@"
    local _w_rc=\$?
    if [ \$_w_rc -eq 0 ]; then
        case "\${1:-}" in
            --user|-u|--theme|-t)
                eval "\$(command welcome --ps1 ${shell_type})"
                ;;
        esac
    fi
    return \$_w_rc
}
case "\$-" in
    *i*)
        ( (command welcome --bg-update || true) </dev/null >/dev/null 2>&1 & )
        command -v clear >/dev/null 2>&1 && clear
        WELCOME_NO_AUTO_UPDATE=1 command welcome
        eval "\$(command welcome --ps1 ${shell_type})"
        ;;
esac
${MARKER_END}
EOF
}

upsert_rc_block() {
    local rc_file="$1"
    local shell_type="$2"
    local rc_display="$3"
    local add_local_path="$4"

    [[ -f "$rc_file" ]] || touch "$rc_file"

    local hook_block=""
    hook_block="$(build_hook_block "$shell_type" "$rc_display" "$add_local_path")"

    if grep -qF "$MARKER_START" "$rc_file"; then
        if ! grep -qF "$MARKER_END" "$rc_file"; then
            echo "Error: found '${MARKER_START}' without matching '${MARKER_END}' in ${rc_file}; refusing to overwrite." >&2
            return 1
        fi
        local tmp_rc="" tmp_clean=""
        tmp_rc="$(mktemp)"
        tmp_clean="$(mktemp)"
        awk -v start="$MARKER_START" -v end="$MARKER_END" '
            $0 == start { skip=1; next }
            $0 == end   { skip=0; next }
            !skip       { print }
        ' "$rc_file" > "$tmp_rc"
        awk 'NF { p=NR } { lines[NR]=$0 } END { for (i=1; i<=p; i++) print lines[i] }' "$tmp_rc" > "$tmp_clean"
        # Preserve symlinks and file permissions by writing into existing file
        cat "$tmp_clean" > "$rc_file"
        rm -f "$tmp_rc" "$tmp_clean"
        if [[ -s "$rc_file" ]]; then
            printf '\n%s\n' "$hook_block" >> "$rc_file"
        else
            printf '%s\n' "$hook_block" >> "$rc_file"
        fi
        echo "Updated welcome hook in ${rc_file}"
    else
        if [[ -s "$rc_file" ]]; then
            printf '\n%s\n' "$hook_block" >> "$rc_file"
        else
            printf '%s\n' "$hook_block" >> "$rc_file"
        fi
        echo "Added welcome hook to ${rc_file}"
    fi
}

install_chafa

chmod +x "$SOURCE_SCRIPT"

BIN_DIR="$(select_bin_dir)"
TARGET_BIN="${BIN_DIR}/welcome"
ln -sf "$SOURCE_SCRIPT" "$TARGET_BIN"
echo "Installed welcome command: ${TARGET_BIN} -> ${SOURCE_SCRIPT}"

if [[ "$SOURCE_SCRIPT" != "$COMPAT_SCRIPT" ]]; then
    ln -sf "$SOURCE_SCRIPT" "$COMPAT_SCRIPT"
    echo "Linked compatibility symlink: ${COMPAT_SCRIPT} -> ${SOURCE_SCRIPT}"
fi

ADD_LOCAL_PATH="0"
if [[ "$BIN_DIR" == "${HOME}/.local/bin" ]]; then
    ADD_LOCAL_PATH="1"
fi

# Detect ~/.bashrc and/or ~/.zshrc automatically
DO_BASH=0
DO_ZSH=0
[[ -f "${HOME}/.bashrc" ]] && DO_BASH=1
[[ -f "${HOME}/.zshrc" ]] && DO_ZSH=1

LOGIN_SHELL="$(basename "${SHELL:-bash}")"
if [[ "$LOGIN_SHELL" == "zsh" ]]; then
    DO_ZSH=1
elif (( DO_BASH == 0 && DO_ZSH == 0 )); then
    DO_BASH=1
else
    [[ "$LOGIN_SHELL" == "bash" ]] && DO_BASH=1
fi

UPDATED_RCS=""
if (( DO_BASH == 1 )); then
    upsert_rc_block "${HOME}/.bashrc" "bash" "~/.bashrc" "$ADD_LOCAL_PATH"
    UPDATED_RCS="~/.bashrc"
fi
if (( DO_ZSH == 1 )); then
    upsert_rc_block "${HOME}/.zshrc" "zsh" "~/.zshrc" "$ADD_LOCAL_PATH"
    [[ -n "$UPDATED_RCS" ]] && UPDATED_RCS="${UPDATED_RCS} and ~/.zshrc" || UPDATED_RCS="~/.zshrc"
fi

if [[ ! -f "${HOME}/.hushlogin" ]]; then
    touch "${HOME}/.hushlogin"
    echo "Created ~/.hushlogin to hide default login MOTD"
fi

echo ""
echo "Done! Previewing dashboard:"
WELCOME_NO_AUTO_UPDATE=1 "$TARGET_BIN"
echo "Reload your shell (e.g. 'source ${UPDATED_RCS%% and *}') or open a new terminal to activate 'welcome' and your prompt."
