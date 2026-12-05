#!/usr/bin/env bash
# lib/config.sh - Persistent user configuration management for welcome (Bash 3.2+)

get_config_dir() {
    if [[ -n "${WELCOME_CONFIG_DIR:-}" ]]; then
        printf '%s' "$WELCOME_CONFIG_DIR"
    else
        printf '%s' "${XDG_CONFIG_HOME:-${HOME}/.config}/termux-welcome"
    fi
}

get_config_file() {
    printf '%s/config.env' "$(get_config_dir)"
}

is_valid_theme() {
    local raw="${1:-}"
    local lower=""
    lower=$(printf '%s' "$raw" | tr '[:upper:]' '[:lower:]')
    case "$lower" in
        cyan|red|green|purple|yellow|white) return 0 ;;
        *) return 1 ;;
    esac
}

normalize_theme() {
    local raw="${1:-}"
    local lower=""
    lower=$(printf '%s' "$raw" | tr '[:upper:]' '[:lower:]')
    case "$lower" in
        cyan|red|green|purple|yellow|white) printf '%s' "$lower" ;;
        *) printf 'cyan' ;;
    esac
}

escape_config_value() {
    local val="$1"
    val=${val//\\/\\\\}
    val=${val//\"/\\\"}
    val=${val//\$/\\\$}
    val=${val//\`/\\\`}
    printf '%s' "$val"
}

ensure_config_exists() {
    local cfg_dir=""
    local cfg_file=""
    cfg_dir="$(get_config_dir)"
    cfg_file="$(get_config_file)"

    if [[ ! -d "$cfg_dir" ]]; then
        mkdir -p "$cfg_dir"
    fi

    if [[ ! -f "$cfg_file" ]]; then
        cat > "$cfg_file" <<'EOF'
# termux-welcome user configuration (persists across updates)
DISPLAY_NAME="SELECEZZ"
USERNAME="$(whoami)"
AVATAR_PATH="$HOME/termux-welcome/avatar.jpg"
THEME_COLOR="cyan"
AUTO_UPDATE="true"
EOF
    fi
}

load_config() {
    ensure_config_exists
    local cfg_file=""
    cfg_file="$(get_config_file)"

    # Reset before sourcing so removed keys cleanly hit defaults
    DISPLAY_NAME=""
    USERNAME=""
    AVATAR_PATH=""
    THEME_COLOR=""
    AUTO_UPDATE=""

    # shellcheck disable=SC1090
    source "$cfg_file"

    DISPLAY_NAME="${DISPLAY_NAME:-SELECEZZ}"
    if [[ -z "${USERNAME:-}" ]]; then
        USERNAME="$(whoami 2>/dev/null || echo user)"
    fi

    local default_home_avatar="${HOME}/termux-welcome/avatar.jpg"
    if [[ -n "${WELCOME_AVATAR:-}" ]]; then
        AVATAR_PATH="$WELCOME_AVATAR"
    elif [[ -z "${AVATAR_PATH:-}" ]]; then
        AVATAR_PATH="${REPO_DIR:-${HOME}/termux-welcome}/avatar.jpg"
    elif [[ "$AVATAR_PATH" == "$default_home_avatar" && ! -f "$AVATAR_PATH" && -n "${REPO_DIR:-}" && -f "${REPO_DIR}/avatar.jpg" ]]; then
        AVATAR_PATH="${REPO_DIR}/avatar.jpg"
    fi

    THEME_COLOR="$(normalize_theme "${THEME_COLOR:-cyan}")"
    AUTO_UPDATE="${AUTO_UPDATE:-true}"
}

set_config_value() {
    local key="$1"
    local val="$2"
    ensure_config_exists

    local cfg_file=""
    cfg_file="$(get_config_file)"
    local escaped=""
    escaped="$(escape_config_value "$val")"
    local new_line="${key}=\"${escaped}\""

    local tmp_file=""
    tmp_file=$(mktemp "${cfg_file}.tmp.XXXXXX")

    if CFG_KEY="$key" CFG_LINE="$new_line" awk '
        BEGIN {
            k = ENVIRON["CFG_KEY"]
            newline = ENVIRON["CFG_LINE"]
            prefix = k "="
            plen = length(prefix)
            updated = 0
        }
        {
            if (substr($0, 1, plen) == prefix) {
                if (!updated) {
                    print newline
                    updated = 1
                }
                next
            }
            print $0
        }
        END {
            if (!updated) {
                print newline
            }
        }
    ' "$cfg_file" > "$tmp_file" && [[ -s "$tmp_file" ]]; then
        mv "$tmp_file" "$cfg_file"
    else
        rm -f "$tmp_file"
        echo "Error: failed to update ${cfg_file}" >&2
        return 1
    fi
}
