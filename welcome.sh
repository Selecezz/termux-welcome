#!/usr/bin/env bash
# welcome.sh - Universal cross-platform terminal welcome dashboard & CLI (Termux, Linux, macOS)

set -u

# POSIX-portable symlink resolution (works on macOS Bash 3.2 without GNU readlink -f)
resolve_repo_dir() {
    local src="${BASH_SOURCE[0]}"
    local dir="" target=""
    while [[ -L "$src" ]]; do
        dir="$(cd -P "$(dirname "$src")" 2>/dev/null && pwd)"
        target="$(readlink "$src" 2>/dev/null || true)"
        [[ -z "$target" ]] && break
        if [[ "$target" == /* ]]; then
            src="$target"
        else
            src="${dir}/${target}"
        fi
    done
    dir="$(cd -P "$(dirname "$src")" 2>/dev/null && pwd)"
    if [[ -d "${dir}/lib" ]]; then
        printf '%s' "$dir"
    elif [[ -d "${HOME}/termux-welcome/lib" ]]; then
        printf '%s' "${HOME}/termux-welcome"
    else
        printf '%s' "$dir"
    fi
}

REPO_DIR="$(resolve_repo_dir)"

# Load modules
# shellcheck disable=SC1091
source "${REPO_DIR}/lib/config.sh"
# shellcheck disable=SC1091
source "${REPO_DIR}/lib/banner.sh"
# shellcheck disable=SC1091
source "${REPO_DIR}/lib/platform.sh"
# shellcheck disable=SC1091
source "${REPO_DIR}/lib/render.sh"

print_help() {
    local cfg_file=""
    cfg_file="$(get_config_file)"
    cat <<EOF
welcome - Universal cross-platform terminal welcome dashboard (Termux, Linux, macOS)

Usage:
  welcome                         Render the welcome dashboard
  welcome --name, -n <TEXT>       Update the big block-letter banner text & preview
  welcome --user, -u <USER>       Update displayed username & PS1 prompt
  welcome --avatar, -a <PATH>     Set custom avatar image (.jpg, .png, .webp, .gif)
  welcome --theme, -t <COLOR>     Switch accent color preset
  welcome --update                Pull latest updates from GitHub & refresh
  welcome --ps1 [bash|zsh]        Print shell-specific 'export PS1=...' snippet
  welcome --help, -h              Show this usage guide

Themes:
  cyan (default), red, green, purple, yellow, white

Config:
  ${cfg_file}
  (Persists across updates; git pull never overwrites your customizations.)

Examples:
  welcome --name "CYBER"
  welcome --user "alex"
  welcome --avatar ~/Pictures/avatar.png
  welcome --theme purple
  welcome --update
EOF
}

run_bg_update() {
    [[ -n "${WELCOME_NO_AUTO_UPDATE:-}" ]] && return 0
    [[ "${AUTO_UPDATE:-true}" == "true" ]] || return 0
    [[ -d "${REPO_DIR}/.git" ]] || return 0
    command -v git >/dev/null 2>&1 || return 0

    (
        local -a cmd=(git -C "$REPO_DIR" pull --ff-only --quiet)
        if command -v timeout >/dev/null 2>&1; then
            cmd=(timeout 3 "${cmd[@]}")
        elif command -v gtimeout >/dev/null 2>&1; then
            cmd=(gtimeout 3 "${cmd[@]}")
        fi
        if command -v flock >/dev/null 2>&1; then
            cmd=(flock -n "${REPO_DIR}/.git/.welcome-sync.lock" "${cmd[@]}")
        fi
        GIT_TERMINAL_PROMPT=0 "${cmd[@]}" </dev/null >/dev/null 2>&1 || true
    ) </dev/null >/dev/null 2>&1 &
}

run_fg_update() {
    if [[ ! -d "${REPO_DIR}/.git" ]] || ! command -v git >/dev/null 2>&1; then
        echo "Error: git repository not found at ${REPO_DIR}" >&2
        return 1
    fi
    if command -v flock >/dev/null 2>&1; then
        flock -w 5 "${REPO_DIR}/.git/.welcome-sync.lock" git -C "$REPO_DIR" pull --ff-only
    else
        git -C "$REPO_DIR" pull --ff-only
    fi
}

cmd_set_name() {
    local new_name="${1:-}"
    if [[ -z "$new_name" ]] || [[ "$new_name" == *$'\n'* ]]; then
        echo "Error: --name requires a non-empty single-line value." >&2
        return 1
    fi
    set_config_value "DISPLAY_NAME" "$new_name"
    load_config
    load_theme_colors "$THEME_COLOR"
    printf 'Updated DISPLAY_NAME to "%s"\n' "$DISPLAY_NAME"
    if (( ${#DISPLAY_NAME} > 12 )); then
        printf 'Note: names over 12 characters use the compact styled header to prevent wrapping.\n'
    fi
    echo ""
    render_banner "$DISPLAY_NAME" "$C_LEFT_BOLD" "$C_RIGHT_BOLD" "$C_LEFT" "$C_RIGHT" "$C_RESET"
    render_divider "$(banner_divider_width "$DISPLAY_NAME")"
    echo ""
}

cmd_set_user() {
    local new_user="${1:-}"
    if [[ -z "$new_user" ]] || [[ "$new_user" == *$'\n'* ]]; then
        echo "Error: --user requires a non-empty single-line username." >&2
        return 1
    fi
    set_config_value "USERNAME" "$new_user"
    load_config
    load_theme_colors "$THEME_COLOR"
    local host=""
    host="$(get_hostname)"
    printf 'Updated USERNAME to "%s"\n' "$USERNAME"
    printf 'Prompt preview:\n'
    printf '  %s╭─[%s%s%s@%s%s%s]-[%s~%s]\n' "$C_RIGHT" "$C_LEFT_BOLD" "$USERNAME" "$C_WHITE" "$C_RIGHT" "$host" "$C_RIGHT" "$C_WHITE" "$C_RIGHT"
    printf '  ╰─%s❯ %s\n' "$C_LEFT_BOLD" "$C_RESET"
    if [[ -z "${WELCOME_WRAPPER_ACTIVE:-}" ]]; then
        printf 'Tip: reload prompt now with: eval "$(welcome --ps1)"\n'
    fi
}

cmd_set_avatar() {
    local src_path="${1:-}"
    if [[ -z "$src_path" ]]; then
        echo "Error: --avatar requires a path to an image file." >&2
        return 1
    fi
    if [[ ! -f "$src_path" ]]; then
        echo "Error: avatar file not found: ${src_path}" >&2
        return 1
    fi

    local base="${src_path##*/}"
    local ext=""
    if [[ "$base" == *.* ]]; then
        ext=$(printf '%s' "${base##*.}" | tr '[:upper:]' '[:lower:]')
    fi
    case "$ext" in
        jpg|jpeg|png|webp|gif) ;;
        *)
            echo "Error: unsupported avatar format '.${ext}'. Supported: .jpg, .jpeg, .png, .webp, .gif" >&2
            return 1
            ;;
    esac

    ensure_config_exists
    local cfg_dir=""
    cfg_dir="$(get_config_dir)"
    local dest="${cfg_dir}/custom_avatar.${ext}"

    # Copy to temp file first so re-applying an existing custom_avatar.* file never deletes the source
    local tmp_avatar=""
    tmp_avatar=$(mktemp "${cfg_dir}/.avatar_tmp.XXXXXX")
    if ! cp "$src_path" "$tmp_avatar"; then
        rm -f "$tmp_avatar"
        echo "Error: failed to copy avatar from ${src_path}" >&2
        return 1
    fi

    rm -f "${cfg_dir}"/custom_avatar.*
    mv "$tmp_avatar" "$dest"

    set_config_value "AVATAR_PATH" "$dest"
    load_config
    load_theme_colors "$THEME_COLOR"
    printf 'Updated AVATAR_PATH to "%s"\n\n' "$AVATAR_PATH"
    render_avatar "$AVATAR_PATH"
    echo ""
}

cmd_set_theme() {
    local color="${1:-}"
    if ! is_valid_theme "$color"; then
        echo "Error: invalid theme '${color}'. Valid themes: cyan, red, green, purple, yellow, white" >&2
        return 1
    fi
    local norm=""
    norm="$(normalize_theme "$color")"
    set_config_value "THEME_COLOR" "$norm"
    load_config
    load_theme_colors "$THEME_COLOR"
    printf 'Updated THEME_COLOR to "%s"\n\n' "$THEME_COLOR"
    render_banner "$DISPLAY_NAME" "$C_LEFT_BOLD" "$C_RIGHT_BOLD" "$C_LEFT" "$C_RIGHT" "$C_RESET"
    render_divider "$(banner_divider_width "$DISPLAY_NAME")"
    echo ""
}

main() {
    if (( $# == 0 )); then
        load_config
        run_bg_update
        render_dashboard
        return 0
    fi

    case "$1" in
        --help|-h)
            if (( $# > 1 )); then
                echo "Error: unexpected extra argument '$2'." >&2
                return 1
            fi
            print_help
            ;;
        --name|-n)
            if (( $# != 2 )); then
                echo "Error: --name expects exactly one value." >&2
                return 1
            fi
            cmd_set_name "$2"
            ;;
        --user|-u)
            if (( $# != 2 )); then
                echo "Error: --user expects exactly one value." >&2
                return 1
            fi
            cmd_set_user "$2"
            ;;
        --avatar|-a)
            if (( $# != 2 )); then
                echo "Error: --avatar expects exactly one image path." >&2
                return 1
            fi
            cmd_set_avatar "$2"
            ;;
        --theme|-t)
            if (( $# != 2 )); then
                echo "Error: --theme expects exactly one color name." >&2
                return 1
            fi
            cmd_set_theme "$2"
            ;;
        --update)
            if (( $# > 1 )); then
                echo "Error: unexpected extra argument '$2'." >&2
                return 1
            fi
            run_fg_update || return 1
            # Re-exec so newly pulled code renders immediately
            WELCOME_NO_AUTO_UPDATE=1 exec bash "${REPO_DIR}/welcome.sh"
            ;;
        --bg-update)
            load_config
            run_bg_update
            ;;
        --ps1)
            if (( $# > 2 )); then
                echo "Error: --ps1 accepts at most one shell argument (bash|zsh)." >&2
                return 1
            fi
            load_config
            local ps1_shell="${2:-}"
            if [[ -z "$ps1_shell" ]]; then
                case "${SHELL##*/}" in
                    zsh) ps1_shell="zsh" ;;
                    *)   ps1_shell="bash" ;;
                esac
            fi
            emit_ps1 "$ps1_shell" "$USERNAME" "$(get_hostname)" "$THEME_COLOR"
            ;;
        *)
            echo "Error: unknown option '$1'. Run 'welcome --help' for usage." >&2
            return 1
            ;;
    esac
}

main "$@"
