#!/usr/bin/env bash
# lib/banner.sh - Pure Bash 3.2+ dynamic 3x3 Unicode block-letter banner generator

_banner_set_glyph() {
    local ch="$1"
    local row="$2"
    BANNER_GLYPH="   "
    case "${ch}:${row}" in
        # Letters A-Z
        "A:1") BANNER_GLYPH="▄▀▄" ;; "A:2") BANNER_GLYPH="█▀█" ;; "A:3") BANNER_GLYPH="▀ ▀" ;;
        "B:1") BANNER_GLYPH="█▀▄" ;; "B:2") BANNER_GLYPH="█▀▄" ;; "B:3") BANNER_GLYPH="▀▀ " ;;
        "C:1") BANNER_GLYPH="█▀▀" ;; "C:2") BANNER_GLYPH="█  " ;; "C:3") BANNER_GLYPH="▀▀▀" ;;
        "D:1") BANNER_GLYPH="█▀▄" ;; "D:2") BANNER_GLYPH="█ █" ;; "D:3") BANNER_GLYPH="▀▀ " ;;
        "E:1") BANNER_GLYPH="█▀▀" ;; "E:2") BANNER_GLYPH="█▀▀" ;; "E:3") BANNER_GLYPH="▀▀▀" ;;
        "F:1") BANNER_GLYPH="█▀▀" ;; "F:2") BANNER_GLYPH="█▀▀" ;; "F:3") BANNER_GLYPH="▀  " ;;
        "G:1") BANNER_GLYPH="█▀▀" ;; "G:2") BANNER_GLYPH="█▄█" ;; "G:3") BANNER_GLYPH="▀▀▀" ;;
        "H:1") BANNER_GLYPH="█ █" ;; "H:2") BANNER_GLYPH="█▀█" ;; "H:3") BANNER_GLYPH="▀ ▀" ;;
        "I:1") BANNER_GLYPH="▀█▀" ;; "I:2") BANNER_GLYPH=" █ " ;; "I:3") BANNER_GLYPH="▀▀▀" ;;
        "J:1") BANNER_GLYPH="▀▀█" ;; "J:2") BANNER_GLYPH="  █" ;; "J:3") BANNER_GLYPH="▀▀ " ;;
        "K:1") BANNER_GLYPH="█ █" ;; "K:2") BANNER_GLYPH="█▀▄" ;; "K:3") BANNER_GLYPH="▀ ▀" ;;
        "L:1") BANNER_GLYPH="█  " ;; "L:2") BANNER_GLYPH="█  " ;; "L:3") BANNER_GLYPH="▀▀▀" ;;
        "M:1") BANNER_GLYPH="█▄█" ;; "M:2") BANNER_GLYPH="█ █" ;; "M:3") BANNER_GLYPH="▀ ▀" ;;
        "N:1") BANNER_GLYPH="█▀█" ;; "N:2") BANNER_GLYPH="█ █" ;; "N:3") BANNER_GLYPH="▀ ▀" ;;
        "O:1") BANNER_GLYPH="▄▀▄" ;; "O:2") BANNER_GLYPH="█ █" ;; "O:3") BANNER_GLYPH=" ▀ " ;;
        "P:1") BANNER_GLYPH="█▀█" ;; "P:2") BANNER_GLYPH="█▀▀" ;; "P:3") BANNER_GLYPH="▀  " ;;
        "Q:1") BANNER_GLYPH="▄▀▄" ;; "Q:2") BANNER_GLYPH="█ █" ;; "Q:3") BANNER_GLYPH=" ▀▄" ;;
        "R:1") BANNER_GLYPH="█▀█" ;; "R:2") BANNER_GLYPH="█▀▄" ;; "R:3") BANNER_GLYPH="▀ ▀" ;;
        "S:1") BANNER_GLYPH="▄▀▀" ;; "S:2") BANNER_GLYPH="▀▀▄" ;; "S:3") BANNER_GLYPH="▀▀▀" ;;
        "T:1") BANNER_GLYPH="▀█▀" ;; "T:2") BANNER_GLYPH=" █ " ;; "T:3") BANNER_GLYPH=" ▀ " ;;
        "U:1") BANNER_GLYPH="█ █" ;; "U:2") BANNER_GLYPH="█ █" ;; "U:3") BANNER_GLYPH="▀▀▀" ;;
        "V:1") BANNER_GLYPH="█ █" ;; "V:2") BANNER_GLYPH="█ █" ;; "V:3") BANNER_GLYPH=" ▀ " ;;
        "W:1") BANNER_GLYPH="█ █" ;; "W:2") BANNER_GLYPH="█ █" ;; "W:3") BANNER_GLYPH="▀▄▀" ;;
        "X:1") BANNER_GLYPH="▀▄▀" ;; "X:2") BANNER_GLYPH=" █ " ;; "X:3") BANNER_GLYPH="▀ ▀" ;;
        "Y:1") BANNER_GLYPH="█ █" ;; "Y:2") BANNER_GLYPH=" ▀ " ;; "Y:3") BANNER_GLYPH=" ▀ " ;;
        "Z:1") BANNER_GLYPH="▀▀█" ;; "Z:2") BANNER_GLYPH="▄▀ " ;; "Z:3") BANNER_GLYPH="▀▀▀" ;;
        # Digits 0-9
        "0:1") BANNER_GLYPH="█▀█" ;; "0:2") BANNER_GLYPH="█ █" ;; "0:3") BANNER_GLYPH="▀▀▀" ;;
        "1:1") BANNER_GLYPH="▄█ " ;; "1:2") BANNER_GLYPH=" █ " ;; "1:3") BANNER_GLYPH="▀▀▀" ;;
        "2:1") BANNER_GLYPH="▀▀█" ;; "2:2") BANNER_GLYPH="▄▀▀" ;; "2:3") BANNER_GLYPH="▀▀▀" ;;
        "3:1") BANNER_GLYPH="▀▀█" ;; "3:2") BANNER_GLYPH=" ▀█" ;; "3:3") BANNER_GLYPH="▀▀▀" ;;
        "4:1") BANNER_GLYPH="█ █" ;; "4:2") BANNER_GLYPH="▀▀█" ;; "4:3") BANNER_GLYPH="  ▀" ;;
        "5:1") BANNER_GLYPH="█▀▀" ;; "5:2") BANNER_GLYPH="▀▀█" ;; "5:3") BANNER_GLYPH="▀▀▀" ;;
        "6:1") BANNER_GLYPH="█▀▀" ;; "6:2") BANNER_GLYPH="█▀█" ;; "6:3") BANNER_GLYPH="▀▀▀" ;;
        "7:1") BANNER_GLYPH="▀▀█" ;; "7:2") BANNER_GLYPH="  █" ;; "7:3") BANNER_GLYPH="  ▀" ;;
        "8:1") BANNER_GLYPH="█▀█" ;; "8:2") BANNER_GLYPH="█▀█" ;; "8:3") BANNER_GLYPH="▀▀▀" ;;
        "9:1") BANNER_GLYPH="█▀█" ;; "9:2") BANNER_GLYPH="▀▀█" ;; "9:3") BANNER_GLYPH="▀▀▀" ;;
        # Symbols
        "-:1") BANNER_GLYPH="   " ;; "-:2") BANNER_GLYPH="▀▀▀" ;; "-:3") BANNER_GLYPH="   " ;;
        "_:1") BANNER_GLYPH="   " ;; "_:2") BANNER_GLYPH="   " ;; "_:3") BANNER_GLYPH="▀▀▀" ;;
        *)     BANNER_GLYPH="   " ;;
    esac
}

banner_glyph_row() {
    _banner_set_glyph "$1" "$2"
    printf '%s' "$BANNER_GLYPH"
}

_banner_normalize() {
    local raw="$1"
    local upper=""
    # Single tr fork (normalizes lowercase and whitespace in one pass)
    upper=$(printf '%s' "$raw" | tr '[:lower:]\n\r\t' '[:upper:]   ')
    # Trim leading/trailing spaces
    upper="${upper#"${upper%%[![:space:]]*}"}"
    upper="${upper%"${upper##*[![:space:]]}"}"
    [[ -z "$upper" ]] && upper="WELCOME"
    printf '%s' "$upper"
}

_banner_div_width_for_len() {
    local n="$1"
    if (( n == 11 )); then
        printf '44'
    elif (( n == 12 )); then
        printf '48'
    else
        printf '40'
    fi
}

banner_divider_width() {
    local name=""
    name="$(_banner_normalize "$1")"
    _banner_div_width_for_len "${#name}"
}

render_banner() {
    local raw_name="${1:-SELECEZZ}"
    local c_left_bold="$2"
    local c_right_bold="$3"
    local c_left="$4"
    local c_right="$5"
    local c_reset="$6"

    local name=""
    name="$(_banner_normalize "$raw_name")"
    local n=${#name}
    local div_w=40
    if (( n == 11 )); then
        div_w=44
    elif (( n == 12 )); then
        div_w=48
    fi

    # Fallback centered styled header when name > 12 chars (keeps total width <= 52 cols)
    if (( n > 12 )); then
        local text="$name"
        if (( ${#text} > 38 )); then
            text="${text:0:37}…"
        fi
        local total_w=$(( ${#text} + 6 )) # "✦  " + text + "  ✦"
        local stage_w=40
        (( total_w > stage_w )) && stage_w=$total_w
        local pad=$(( 2 + (stage_w - total_w) / 2 ))
        (( pad < 2 )) && pad=2
        local indent=""
        printf -v indent '%*s' "$pad" ''
        local half=$(( (${#text} + 1) / 2 ))
        local left_txt="${text:0:$half}"
        local right_txt="${text:$half}"
        printf '%s%s✦  %s%s%s%s  ✦%s\n' \
            "$indent" "$c_left_bold" "$left_txt" "$c_right_bold" "$right_txt" "$c_right_bold" "$c_reset"
        return 0
    fi

    # 3x3 block-letter banner for 1..12 chars
    local banner_w=$(( n * 4 - 1 ))
    local pad=$(( 2 + (div_w - banner_w) / 2 ))
    (( pad < 2 )) && pad=2
    local indent=""
    printf -v indent '%*s' "$pad" ''

    local split=$(( (n + 1) / 2 ))
    local row=1 i=0 ch="" left_str="" right_str=""
    local c_l="" c_r=""

    for row in 1 2 3; do
        left_str=""
        right_str=""
        i=0
        while (( i < n )); do
            ch="${name:$i:1}"
            _banner_set_glyph "$ch" "$row"
            if (( i < split )); then
                [[ -n "$left_str" ]] && left_str="${left_str} "
                left_str="${left_str}${BANNER_GLYPH}"
            else
                [[ -n "$right_str" ]] && right_str="${right_str} "
                right_str="${right_str}${BANNER_GLYPH}"
            fi
            i=$((i + 1))
        done

        if (( row < 3 )); then
            c_l="$c_left_bold"
            c_r="$c_right_bold"
        else
            c_l="$c_left"
            c_r="$c_right"
        fi

        if [[ -n "$right_str" ]]; then
            printf '%s%s%s %s%s%s\n' "$indent" "$c_l" "$left_str" "$c_r" "$right_str" "$c_reset"
        else
            printf '%s%s%s%s\n' "$indent" "$c_l" "$left_str" "$c_reset"
        fi
    done
}
