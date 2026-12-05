#!/usr/bin/env bash
# lib/render.sh - Theme palettes, chafa + Unicode pixel avatar, dashboard renderer, Bash/Zsh PS1

load_theme_colors() {
    local theme=""
    theme="$(normalize_theme "${1:-cyan}")"

    # Raw SGR codes (used for both ANSI vars and Bash/Zsh PS1)
    case "$theme" in
        red)
            SGR_LEFT="91";    SGR_LEFT_BOLD="1;91"
            SGR_RIGHT="93";   SGR_RIGHT_BOLD="1;93"
            ;;
        green)
            SGR_LEFT="92";    SGR_LEFT_BOLD="1;92"
            SGR_RIGHT="96";   SGR_RIGHT_BOLD="1;96"
            ;;
        purple)
            SGR_LEFT="95";    SGR_LEFT_BOLD="1;95"
            SGR_RIGHT="96";   SGR_RIGHT_BOLD="1;96"
            ;;
        yellow)
            SGR_LEFT="93";    SGR_LEFT_BOLD="1;93"
            SGR_RIGHT="91";   SGR_RIGHT_BOLD="1;91"
            ;;
        white)
            SGR_LEFT="97";    SGR_LEFT_BOLD="1;97"
            SGR_RIGHT="37";   SGR_RIGHT_BOLD="1;37"
            ;;
        *) # cyan (default: signature vibrant red + bright cyan)
            SGR_LEFT="91";    SGR_LEFT_BOLD="1;91"
            SGR_RIGHT="96";   SGR_RIGHT_BOLD="1;96"
            ;;
    esac

    C_LEFT=$'\e['"${SGR_LEFT}m"
    C_LEFT_BOLD=$'\e['"${SGR_LEFT_BOLD}m"
    C_RIGHT=$'\e['"${SGR_RIGHT}m"
    C_RIGHT_BOLD=$'\e['"${SGR_RIGHT_BOLD}m"
    C_WHITE=$'\e[97m'
    C_DIM=$'\e[38;5;240m'
    C_BG_BLK=$'\e[40m'
    C_RESET=$'\e[0m'
}

fit_val() {
    local str="$1"
    local max=34
    if (( ${#str} > max )); then
        printf '%s…' "${str:0:$((max - 1))}"
    else
        printf '%s' "$str"
    fi
}

repeat_char() {
    local ch="$1"
    local count="$2"
    local out=""
    if (( count > 0 )); then
        printf -v out '%*s' "$count" ''
        out=${out// /$ch}
    fi
    printf '%s' "$out"
}

make_mem_bar() {
    local pct="$1"
    local width=8
    local filled=$(( (pct * width + 50) / 100 ))
    (( filled > width )) && filled=$width
    (( filled < 0 )) && filled=0
    local empty=$(( width - filled ))
    local f_str="" e_str=""
    f_str=$(repeat_char '█' "$filled")
    e_str=$(repeat_char '░' "$empty")
    printf '%s[%s%s%s%s]%s' "$C_RIGHT" "$C_LEFT" "$f_str" "$C_DIM" "$e_str" "$C_RIGHT"
}

render_pixel_fallback_avatar() {
    local hint="$1"
    local fb_w=32
    local pad_left=5 # centers 34-col frame over 40-col divider (2 + (40 - 34)/2)
    local indent=""
    printf -v indent '%*s' "$pad_left" ''
    local bar_l="" bar_r=""
    bar_l=$(repeat_char '─' 16)
    bar_r=$(repeat_char '─' 16)

    if (( ${#hint} > fb_w )); then
        hint="${hint:0:$fb_w}"
    fi
    local h_pad_l=$(( (fb_w - ${#hint}) / 2 ))
    local h_pad_r=$(( fb_w - ${#hint} - h_pad_l ))
    local hp_l="" hp_r=""
    hp_l=$(repeat_char ' ' "$h_pad_l")
    hp_r=$(repeat_char ' ' "$h_pad_r")

    printf '%s%s╭%s%s%s╮%s\n' "$indent" "$C_LEFT" "$bar_l" "$C_RIGHT" "$bar_r" "$C_RESET"
    printf '%s%s│%s                                %s%s│%s\n' "$indent" "$C_LEFT" "$C_BG_BLK" "$C_RESET" "$C_RIGHT" "$C_RESET"
    printf '%s%s│%s            %s▄██████▄%s            %s%s│%s\n' "$indent" "$C_LEFT" "$C_BG_BLK" "$C_RIGHT_BOLD" "$C_BG_BLK" "$C_RESET" "$C_RIGHT" "$C_RESET"
    printf '%s%s│%s          %s▄██████████▄%s          %s%s│%s\n' "$indent" "$C_LEFT" "$C_BG_BLK" "$C_RIGHT" "$C_BG_BLK" "$C_RESET" "$C_RIGHT" "$C_RESET"
    printf '%s%s│%s          %s██%s %s▀▀%s  %s▀▀%s %s██%s          %s%s│%s\n' "$indent" "$C_LEFT" "$C_BG_BLK" "$C_RIGHT" "$C_BG_BLK" "$C_LEFT_BOLD" "$C_BG_BLK" "$C_LEFT_BOLD" "$C_BG_BLK" "$C_RIGHT" "$C_BG_BLK" "$C_RESET" "$C_RIGHT" "$C_RESET"
    printf '%s%s│%s          %s██%s  %s▄▄▄▄%s  %s██%s          %s%s│%s\n' "$indent" "$C_LEFT" "$C_BG_BLK" "$C_RIGHT" "$C_BG_BLK" "$C_WHITE" "$C_BG_BLK" "$C_RIGHT" "$C_BG_BLK" "$C_RESET" "$C_RIGHT" "$C_RESET"
    printf '%s%s│%s          %s▀██████████▀%s          %s%s│%s\n' "$indent" "$C_LEFT" "$C_BG_BLK" "$C_RIGHT" "$C_BG_BLK" "$C_RESET" "$C_RIGHT" "$C_RESET"
    printf '%s%s│%s        %s▄██▀▀%s██████%s▀▀██▄%s        %s%s│%s\n' "$indent" "$C_LEFT" "$C_BG_BLK" "$C_LEFT" "$C_RIGHT" "$C_LEFT" "$C_BG_BLK" "$C_RESET" "$C_RIGHT" "$C_RESET"
    printf '%s%s│%s        %s███%s  %s██████%s  %s███%s        %s%s│%s\n' "$indent" "$C_LEFT" "$C_BG_BLK" "$C_LEFT" "$C_BG_BLK" "$C_RIGHT" "$C_BG_BLK" "$C_LEFT" "$C_BG_BLK" "$C_RESET" "$C_RIGHT" "$C_RESET"
    printf '%s%s│%s                                %s%s│%s\n' "$indent" "$C_LEFT" "$C_BG_BLK" "$C_RESET" "$C_RIGHT" "$C_RESET"
    printf '%s%s│%s%s%s%s%s%s%s│%s\n' "$indent" "$C_LEFT" "$C_BG_BLK" "$C_DIM" "$hp_l" "$hint" "$hp_r" "$C_RESET" "$C_RIGHT" "$C_RESET"
    printf '%s%s╰%s%s%s╯%s\n' "$indent" "$C_LEFT" "$bar_l" "$C_RIGHT" "$bar_r" "$C_RESET"
}

render_avatar() {
    local img_path="${1:-${AVATAR_PATH:-}}"
    local use_chafa=1
    if [[ -n "${WELCOME_DISABLE_CHAFA:-}" ]] || ! command -v chafa >/dev/null 2>&1; then
        use_chafa=0
    fi

    if (( use_chafa == 1 )) && [[ -n "$img_path" && -f "$img_path" ]]; then
        local raw_output=""
        raw_output=$(chafa --probe=off --format symbols --symbols block --colors full --size 32x16 --animate off "$img_path" 2>/dev/null \
            || chafa --format symbols --symbols block --colors full --size 32x16 --animate off "$img_path" 2>/dev/null || true)

        if [[ -n "$raw_output" ]]; then
            local stripped_cursor="" stripped_ansi=""
            stripped_cursor=$(printf '%s\n' "$raw_output" | tr -d '\r' | sed -E $'s/\033\\[\\?25[lh]//g')
            stripped_ansi=$(printf '%s\n' "$stripped_cursor" | sed -E $'s/\033\\[[0-9;?]*[ -/]*[@-~]//g')

            local -a raw_arr=()
            local -a clean_arr=()
            local line=""
            while IFS= read -r line; do
                raw_arr[${#raw_arr[@]}]="$line"
            done <<EOF
$stripped_cursor
EOF
            while IFS= read -r line; do
                clean_arr[${#clean_arr[@]}]="$line"
            done <<EOF
$stripped_ansi
EOF

            local -a r_lines=()
            local -a r_widths=()
            local max_w=0
            local idx=0 total=${#raw_arr[@]} w=0 clean_line=""
            while (( idx < total )); do
                clean_line="${clean_arr[$idx]:-}"
                w=${#clean_line}
                if (( w > 0 )); then
                    r_lines[${#r_lines[@]}]="${raw_arr[$idx]}"
                    r_widths[${#r_widths[@]}]="$w"
                    (( w > max_w )) && max_w=$w
                fi
                idx=$((idx + 1))
            done

            if (( ${#r_lines[@]} > 0 && max_w > 0 )); then
                local frame_w=$(( max_w + 2 ))
                local pad_left=$(( 2 + (40 - frame_w) / 2 ))
                (( pad_left < 2 )) && pad_left=2
                local indent=""
                printf -v indent '%*s' "$pad_left" ''
                local half_l=$(( max_w / 2 ))
                local half_r=$(( max_w - half_l ))
                local bar_l="" bar_r=""
                bar_l=$(repeat_char '─' "$half_l")
                bar_r=$(repeat_char '─' "$half_r")

                printf '%s%s╭%s%s%s╮%s\n' "$indent" "$C_LEFT" "$bar_l" "$C_RIGHT" "$bar_r" "$C_RESET"
                local i=0 rpad=""
                while (( i < ${#r_lines[@]} )); do
                    rpad=""
                    if (( r_widths[i] < max_w )); then
                        rpad=$(repeat_char ' ' $(( max_w - r_widths[i] )))
                    fi
                    printf '%s%s│%s%s%s%s%s│%s\n' "$indent" "$C_LEFT" "$C_RESET" "${r_lines[$i]}" "$C_RESET" "$rpad" "$C_RIGHT" "$C_RESET"
                    i=$((i + 1))
                done
                printf '%s%s╰%s%s%s╯%s\n' "$indent" "$C_LEFT" "$bar_l" "$C_RIGHT" "$bar_r" "$C_RESET"
                return 0
            fi
        fi
    fi

    local hint="welcome --avatar /path/to/img"
    if [[ -n "$img_path" && -f "$img_path" ]] && (( use_chafa == 0 )); then
        hint="Install chafa for photo avatar"
    fi
    render_pixel_fallback_avatar "$hint"
}

render_divider() {
    local width="${1:-40}"
    local half_l=$(( width / 2 ))
    local half_r=$(( width - half_l ))
    local bar_l="" bar_r=""
    bar_l=$(repeat_char '─' "$half_l")
    bar_r=$(repeat_char '─' "$half_r")
    printf '  %s%s%s%s%s\n' "$C_LEFT" "$bar_l" "$C_RIGHT" "$bar_r" "$C_RESET"
}

_fit_val_var() {
    local var_name="$1"
    local str="$2"
    local max=34
    if (( ${#str} > max )); then
        printf -v "$var_name" '%s…' "${str:0:$((max - 1))}"
    else
        printf -v "$var_name" '%s' "$str"
    fi
}

render_dashboard() {
    load_theme_colors "${THEME_COLOR:-cyan}"
    # Prime platform cache once in current shell to avoid repeated forks across collectors
    _WELCOME_PLATFORM_CACHE="$(detect_platform)"

    local val_user="" val_device="" val_os="" val_kernel="" val_uptime=""
    local val_storage="" val_ip="" val_pkgs="" mem_raw="" val_mem=""

    _fit_val_var val_user    "$(get_user_host "${USERNAME:-}")"
    _fit_val_var val_device  "$(get_device)"
    _fit_val_var val_os      "$(get_os)"
    _fit_val_var val_kernel  "$(get_kernel)"
    _fit_val_var val_uptime  "$(get_uptime)"
    _fit_val_var val_storage "$(get_storage)"
    _fit_val_var val_ip      "$(get_local_ip)"
    _fit_val_var val_pkgs    "$(get_packages)"

    mem_raw=$(get_memory)
    if [[ -n "$mem_raw" ]]; then
        local m_used="" m_total="" m_pct="" mem_bar=""
        read -r m_used m_total m_pct <<EOF
$mem_raw
EOF
        mem_bar=$(make_mem_bar "$m_pct")
        val_mem="${C_WHITE}${m_used}/${m_total} ${mem_bar} ${C_WHITE}${m_pct}%${C_RESET}"
    else
        val_mem="${C_WHITE}n/a${C_RESET}"
    fi

    local norm_name=""
    norm_name="$(_banner_normalize "${DISPLAY_NAME:-SELECEZZ}")"
    local div_w=""
    div_w=$(_banner_div_width_for_len "${#norm_name}")
    local color_bar=$'\e[90m███\e[91m███\e[92m███\e[93m███\e[94m███\e[95m███\e[96m███\e[97m███'"${C_RESET}"

    echo ""
    render_avatar "${AVATAR_PATH:-}"
    echo ""
    render_banner "$norm_name" "$C_LEFT_BOLD" "$C_RIGHT_BOLD" "$C_LEFT" "$C_RIGHT" "$C_RESET"
    render_divider "$div_w"
    printf '  %sUser    %s:%s %s%s%s\n' "$C_RIGHT" "$C_LEFT" "$C_RESET" "$C_WHITE" "$val_user" "$C_RESET"
    printf '  %sDevice  %s:%s %s%s%s\n' "$C_RIGHT" "$C_LEFT" "$C_RESET" "$C_WHITE" "$val_device" "$C_RESET"
    printf '  %sOS      %s:%s %s%s%s\n' "$C_RIGHT" "$C_LEFT" "$C_RESET" "$C_WHITE" "$val_os" "$C_RESET"
    printf '  %sKernel  %s:%s %s%s%s\n' "$C_RIGHT" "$C_LEFT" "$C_RESET" "$C_WHITE" "$val_kernel" "$C_RESET"
    printf '  %sUptime  %s:%s %s%s%s\n' "$C_RIGHT" "$C_LEFT" "$C_RESET" "$C_WHITE" "$val_uptime" "$C_RESET"
    printf '  %sMemory  %s:%s %s\n'      "$C_RIGHT" "$C_LEFT" "$C_RESET" "$val_mem"
    printf '  %sStorage %s:%s %s%s%s\n' "$C_RIGHT" "$C_LEFT" "$C_RESET" "$C_WHITE" "$val_storage" "$C_RESET"
    printf '  %sLocal IP%s:%s %s%s%s\n' "$C_RIGHT" "$C_LEFT" "$C_RESET" "$C_WHITE" "$val_ip" "$C_RESET"
    printf '  %sPackages%s:%s %s%s%s\n' "$C_RIGHT" "$C_LEFT" "$C_RESET" "$C_WHITE" "$val_pkgs" "$C_RESET"
    echo ""
    printf '  %s\n' "$color_bar"
    echo ""
}

# Bash 3.2-safe single-quote escaper (avoids compat32 patsub_replacement quirks)
_escape_sq() {
    local s="$1"
    local sq="'"
    local out=""
    while [[ "$s" == *"$sq"* ]]; do
        out="${out}${s%%"$sq"*}'\\''"
        s="${s#*"$sq"}"
    done
    printf '%s%s' "$out" "$s"
}

# Neutralize shell prompt expansions (promptvars in Bash; % and PROMPT_SUBST in Zsh)
_escape_ps1_text() {
    local shell_type="$1"
    local s="$2"
    if [[ "$shell_type" == "zsh" ]]; then
        s="${s//\\/\\\\}"
        s="${s//%/%%}"
        s="${s//\$/\\\$}"
        s="${s//\`/\\\`}"
    else
        s="${s//\\/\\\\}"
        s="${s//\$/\\\\\$}"
        s="${s//\`/\\\\\`}"
    fi
    _escape_sq "$s"
}

emit_ps1() {
    local shell_type="${1:-bash}"
    local user="${2:-${USERNAME:-user}}"
    local host="${3:-$(get_hostname)}"
    local theme="${4:-${THEME_COLOR:-cyan}}"

    load_theme_colors "$theme"

    local u_esc="" h_esc=""
    u_esc=$(_escape_ps1_text "$shell_type" "$user")
    h_esc=$(_escape_ps1_text "$shell_type" "$host")

    if [[ "$shell_type" == "zsh" ]]; then
        # Zsh requires real ESC bytes inside %{...%} (literal \e is not expanded by Zsh PS1)
        local esc=$'\033'
        local nl=$'\n'
        local z_ps1="%{${esc}[${SGR_RIGHT}m%}╭─[%{${esc}[${SGR_LEFT_BOLD}m%}${u_esc}%{${esc}[97m%}@%{${esc}[${SGR_RIGHT}m%}${h_esc}%{${esc}[${SGR_RIGHT}m%}]-[%{${esc}[97m%}%~%{${esc}[${SGR_RIGHT}m%}]${nl}╰─%{${esc}[${SGR_LEFT_BOLD}m%}❯ %{${esc}[0m%}"
        printf "export PS1='%s'\n" "$z_ps1"
    else
        local b_ps1="\\[\\e[${SGR_RIGHT}m\\]╭─[\\[\\e[${SGR_LEFT_BOLD}m\\]${u_esc}\\[\\e[97m\\]@\\[\\e[${SGR_RIGHT}m\\]${h_esc}\\[\\e[${SGR_RIGHT}m\\]]-[\\[\\e[97m\\]\\w\\[\\e[${SGR_RIGHT}m\\]]\\n╰─\\[\\e[${SGR_LEFT_BOLD}m\\]❯ \\[\\e[0m\\]"
        printf "export PS1='%s'\n" "$b_ps1"
    fi
}
