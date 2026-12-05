#!/usr/bin/env bash
# welcome.sh - Stacked Termux startup dashboard with TrueColor avatar & auto-sync (< 54 cols)

set -u

# Matching two-line PS1 prompt snippet (vibrant red & cyan):
# ╭─[selecezz@termux]-[~]
# ╰─❯
PROMPT_PS1='\[\e[96m\]╭─[\[\e[1;91m\]selecezz\[\e[97m\]@\[\e[96m\]termux\[\e[96m\]]-[\[\e[97m\]\w\[\e[96m\]]\n╰─\[\e[1;91m\]❯ \[\e[0m\]'

if [[ "${1:-}" == "--ps1" ]]; then
    printf "export PS1='%s'\n" "$PROMPT_PS1"
    exit 0
fi

# Resolve actual repository directory (follows ~/welcome.sh symlink -> ~/termux-welcome)
resolve_repo_dir() {
    local src="${BASH_SOURCE[0]}"
    if command -v readlink >/dev/null 2>&1; then
        local real=""
        real=$(readlink -f "$src" 2>/dev/null || true)
        [[ -n "$real" ]] && src="$real"
    fi
    local dir=""
    dir="$(cd "$(dirname "$src")" 2>/dev/null && pwd)"
    if [[ -d "${dir}/.git" || -f "${dir}/avatar.jpg" ]]; then
        printf '%s' "$dir"
    elif [[ -d "${HOME}/termux-welcome" ]]; then
        printf '%s' "${HOME}/termux-welcome"
    else
        printf '%s' "$dir"
    fi
}

REPO_DIR="$(resolve_repo_dir)"
AVATAR_FILE="${WELCOME_AVATAR:-${REPO_DIR}/avatar.jpg}"

# Optional manual foreground update: bash ~/welcome.sh --update
if [[ "${1:-}" == "--update" ]]; then
    if [[ -d "${REPO_DIR}/.git" ]] && command -v git >/dev/null 2>&1; then
        if command -v flock >/dev/null 2>&1; then
            flock -w 5 "${REPO_DIR}/.git/.welcome-sync.lock" git -C "$REPO_DIR" pull --ff-only
        else
            git -C "$REPO_DIR" pull --ff-only
        fi
    else
        echo "Error: git repository not found at ${REPO_DIR}" >&2
        exit 1
    fi
    exit 0
fi

# Silent, non-blocking auto-update on launch (3-second timeout; never slows offline startup)
auto_update_repo() {
    [[ -n "${WELCOME_NO_AUTO_UPDATE:-}" ]] && return 0
    [[ -d "${REPO_DIR}/.git" ]] || return 0
    command -v git >/dev/null 2>&1 || return 0
    (
        local -a cmd=(git -C "$REPO_DIR" pull --ff-only --quiet)
        command -v timeout >/dev/null 2>&1 && cmd=(timeout 3 "${cmd[@]}")
        command -v flock >/dev/null 2>&1 && cmd=(flock -n "${REPO_DIR}/.git/.welcome-sync.lock" "${cmd[@]}")
        GIT_TERMINAL_PROMPT=0 "${cmd[@]}" </dev/null >/dev/null 2>&1 || true
    ) </dev/null >/dev/null 2>&1 &
}

auto_update_repo

# ANSI Palette (vibrant red, bright cyan, crisp white, muted gray)
C_RED=$'\e[91m'
C_RED_BOLD=$'\e[1;91m'
C_CYAN=$'\e[96m'
C_CYAN_BOLD=$'\e[1;96m'
C_WHITE=$'\e[97m'
C_DIM=$'\e[38;5;240m'
C_BG_BLK=$'\e[40m'
C_RESET=$'\e[0m'

# Keep all stat rows strictly under 54 visible columns:
# Left indent (2) + label (8) + " : " (3) + max value (34) = 47 cols max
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
    (( count > 0 )) && { printf -v out '%*s' "$count" ''; out=${out// /$ch}; }
    printf '%s' "$out"
}

# Render avatar.jpg inside a centered red/cyan rounded frame (<= 42 cols wide)
render_avatar() {
    local img_path="$AVATAR_FILE"

    # Fallback check: auto-install chafa if missing (with timeout so offline startup never hangs)
    if [[ -f "$img_path" ]] && ! command -v chafa >/dev/null 2>&1; then
        if command -v pkg >/dev/null 2>&1 && [[ -z "${WELCOME_NO_AUTO_INSTALL:-}" ]]; then
            if command -v timeout >/dev/null 2>&1; then
                timeout 25 pkg install -y chafa </dev/null >/dev/null 2>&1 || true
            else
                pkg install -y chafa </dev/null >/dev/null 2>&1 || true
            fi
        fi
    fi

    if [[ -f "$img_path" ]] && command -v chafa >/dev/null 2>&1; then
        local raw_output=""
        raw_output=$(chafa --probe=off --format symbols --symbols block --colors full --size 36x18 --animate off "$img_path" 2>/dev/null \
            || chafa --format symbols --symbols block --colors full --size 36x18 --animate off "$img_path" 2>/dev/null || true)

        if [[ -n "$raw_output" ]]; then
            printf '%s\n' "$raw_output" | awk \
                -v red="$C_RED" \
                -v cyan="$C_CYAN" \
                -v rst="$C_RESET" '
                function rep(ch, n,    s, i) {
                    s = ""
                    for (i = 0; i < n; i++) s = s ch
                    return s
                }
                {
                    gsub(/\r/, "")
                    gsub(/\033\[\?25[lh]/, "")
                    if ($0 == "") next
                    plain = $0
                    gsub(/\033\[[0-9;?]*[ -\/]*[@-~]/, "", plain)
                    w = length(plain)
                    if (w == 0) next
                    n++
                    lines[n] = $0
                    widths[n] = w
                    if (w > max_w) max_w = w
                }
                END {
                    if (n == 0 || max_w == 0) exit 1
                    frame_w = max_w + 2
                    pad_left = 2 + int((40 - frame_w) / 2)
                    if (pad_left < 2) pad_left = 2
                    indent = rep(" ", pad_left)
                    half_l = int(max_w / 2)
                    half_r = max_w - half_l
                    bar_l = rep("─", half_l)
                    bar_r = rep("─", half_r)

                    printf "%s%s╭%s%s%s╮%s\n", indent, red, bar_l, cyan, bar_r, rst
                    for (i = 1; i <= n; i++) {
                        rpad = (widths[i] < max_w) ? rep(" ", max_w - widths[i]) : ""
                        printf "%s%s│%s%s%s%s%s│%s\n", indent, red, rst, lines[i], rst, rpad, cyan, rst
                    }
                    printf "%s%s╰%s%s%s╯%s\n", indent, red, bar_l, cyan, bar_r, rst
                }
            ' && return 0
        fi
    fi

    # Clean fallback frame when avatar.jpg is absent or chafa isn't available yet
    local fb_w=36
    local fb_indent="   "
    local fb_bar_l="" fb_bar_r=""
    fb_bar_l=$(repeat_char '─' 18)
    fb_bar_r=$(repeat_char '─' 18)
    local fb_note="Place avatar.jpg in ~/termux-welcome"
    if [[ -f "$img_path" ]] && ! command -v chafa >/dev/null 2>&1; then
        fb_note="Run: pkg install -y chafa"
    fi
    local note_pad_l=$(( (fb_w - ${#fb_note}) / 2 ))
    (( note_pad_l < 0 )) && note_pad_l=0
    local note_pad_r=$(( fb_w - ${#fb_note} - note_pad_l ))
    (( note_pad_r < 0 )) && note_pad_r=0
    local np_l="" np_r=""
    np_l=$(repeat_char ' ' "$note_pad_l")
    np_r=$(repeat_char ' ' "$note_pad_r")

    printf '%s%s╭%s%s%s╮%s\n' "$fb_indent" "$C_RED" "$fb_bar_l" "$C_CYAN" "$fb_bar_r" "$C_RESET"
    printf '%s%s│%s%s                                    %s%s│%s\n' "$fb_indent" "$C_RED" "$C_BG_BLK" "$C_CYAN" "$C_RESET" "$C_CYAN" "$C_RESET"
    printf '%s%s│%s%s        %s✦%s   %s★ ──────── ★%s   %s✦%s        %s%s│%s\n' "$fb_indent" "$C_RED" "$C_BG_BLK" "$C_CYAN" "$C_CYAN_BOLD" "$C_CYAN" "$C_RED_BOLD" "$C_CYAN" "$C_CYAN_BOLD" "$C_CYAN" "$C_RESET" "$C_CYAN" "$C_RESET"
    printf '%s%s│%s%s                                    %s%s│%s\n' "$fb_indent" "$C_RED" "$C_BG_BLK" "$C_CYAN" "$C_RESET" "$C_CYAN" "$C_RESET"
    printf '%s%s│%s%s%s%s%s%s%s│%s\n' "$fb_indent" "$C_RED" "$C_BG_BLK" "$C_DIM" "$np_l" "${fb_note:0:$fb_w}" "$np_r" "$C_RESET" "$C_CYAN" "$C_RESET"
    printf '%s%s│%s%s                                    %s%s│%s\n' "$fb_indent" "$C_RED" "$C_BG_BLK" "$C_CYAN" "$C_RESET" "$C_CYAN" "$C_RESET"
    printf '%s%s╰%s%s%s╯%s\n' "$fb_indent" "$C_RED" "$fb_bar_l" "$C_CYAN" "$fb_bar_r" "$C_RESET"
}

# --- System Collectors ---
get_device() {
    local model=""
    if command -v getprop >/dev/null 2>&1; then
        model=$(getprop ro.product.model 2>/dev/null || true)
    fi
    [[ -n "$model" ]] && echo "$model" || echo "Android"
}

get_os() {
    local ver=""
    if command -v getprop >/dev/null 2>&1; then
        ver=$(getprop ro.build.version.release 2>/dev/null || true)
    fi
    if [[ -n "$ver" ]]; then
        echo "Android ${ver} ($(uname -m))"
    else
        echo "Android ($(uname -m))"
    fi
}

get_kernel() {
    uname -r 2>/dev/null | cut -d'-' -f1
}

get_uptime() {
    local up=""
    if command -v uptime >/dev/null 2>&1; then
        up=$(uptime -p 2>/dev/null | sed 's/^up //' || true)
        if [[ -z "$up" ]]; then
            up=$(uptime 2>/dev/null | awk -F'up ' '{split($2, a, ",[[:space:]]*[0-9]+ user"); gsub(/^[[:space:]]+|[[:space:],]+$/, "", a[1]); print a[1]}' || true)
        fi
    fi
    if [[ -z "$up" && -r /proc/uptime ]]; then
        up=$(awk '{s=int($1); d=int(s/86400); h=int((s%86400)/3600); m=int((s%3600)/60); printf "%dd %dh %dm", d, h, m}' /proc/uptime)
    fi
    [[ -z "$up" ]] && up="unknown"
    if (( ${#up} > 34 )); then
        up=$(printf '%s' "$up" | sed -E 's/ weeks?/w/g; s/ days?/d/g; s/ hours?/h/g; s/ minutes?/m/g; s/,//g')
    fi
    echo "$up"
}

get_memory() {
    if [[ -r /proc/meminfo ]]; then
        awk '
            /^MemTotal:/     { total = $2 }
            /^MemAvailable:/ { avail = $2 }
            END {
                if (total > 0) {
                    used = total - avail;
                    pct = int((used * 100) / total + 0.5);
                    if (pct < 0) pct = 0;
                    if (pct > 100) pct = 100;
                    printf "%.1fG %.1fG %d", used/1048576, total/1048576, pct;
                }
            }
        ' /proc/meminfo
    fi
}

make_mem_bar() {
    local pct="$1"
    local width=8
    local filled=$(( (pct * width + 50) / 100 ))
    (( filled > width )) && filled=$width
    local empty=$(( width - filled ))
    local f_str="" e_str=""
    f_str=$(repeat_char '█' "$filled")
    e_str=$(repeat_char '░' "$empty")
    printf '%s[%s%s%s%s]%s' "$C_CYAN" "$C_RED" "$f_str" "$C_DIM" "$e_str" "$C_CYAN"
}

get_storage() {
    local out=""
    out=$(df -Ph /data 2>/dev/null | awk 'NR==2 {printf "%s / %s (%s)", $3, $2, $5}')
    if [[ -z "$out" ]]; then
        out=$(df -h /data 2>/dev/null | tr '\n' ' ' | awk '{for(i=1;i<=NF;i++) if($i ~ /%$/) {printf "%s / %s (%s)", $(i-2), $(i-3), $i; exit}}')
    fi
    [[ -n "$out" ]] && echo "$out" || echo "n/a"
}

get_local_ip() {
    local ip_addr=""
    if command -v ip >/dev/null 2>&1; then
        ip_addr=$(ip route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="src"){print $(i+1); exit}}')
        if [[ -z "$ip_addr" ]]; then
            ip_addr=$(ip route 2>/dev/null | awk '/src/ {for(i=1;i<=NF;i++) if($i=="src"){print $(i+1); exit}}')
        fi
    fi
    if [[ -z "$ip_addr" ]] && command -v ifconfig >/dev/null 2>&1; then
        ip_addr=$(ifconfig 2>/dev/null | awk '/inet / && $2 != "127.0.0.1" {sub(/^addr:/, "", $2); print $2; exit}')
    fi
    [[ -n "$ip_addr" ]] && echo "$ip_addr" || echo "127.0.0.1"
}

get_packages() {
    local count=""
    if command -v dpkg >/dev/null 2>&1; then
        count=$(dpkg -l 2>/dev/null | grep -c '^ii' || true)
    fi
    [[ -n "$count" ]] && echo "${count} (dpkg)" || echo "n/a"
}

# Collect all stats
VAL_USER="selecezz@termux"
VAL_DEVICE=$(fit_val "$(get_device)")
VAL_OS=$(fit_val "$(get_os)")
VAL_KERNEL=$(fit_val "$(get_kernel)")
VAL_UPTIME=$(fit_val "$(get_uptime)")
VAL_STORAGE=$(fit_val "$(get_storage)")
VAL_IP=$(fit_val "$(get_local_ip)")
VAL_PKGS=$(fit_val "$(get_packages)")

MEM_RAW=$(get_memory)
if [[ -n "$MEM_RAW" ]]; then
    read -r m_used m_total m_pct <<< "$MEM_RAW"
    MEM_BAR=$(make_mem_bar "$m_pct")
    VAL_MEM="${C_WHITE}${m_used}/${m_total} ${MEM_BAR} ${C_WHITE}${m_pct}%${C_RESET}"
else
    VAL_MEM="${C_WHITE}n/a${C_RESET}"
fi

# --- Render Stacked Vertical Layout ---
COLOR_BAR="\e[90m███\e[91m███\e[92m███\e[93m███\e[94m███\e[95m███\e[96m███\e[97m███${C_RESET}"

echo ""
render_avatar
echo ""
# Compact bold SELECEZZ banner (31 cols wide, centered above 40-col divider)
printf '      %s▄▀▀ █▀▀ █   █▀▀ %s█▀▀ █▀▀ ▀▀█ ▀▀█%s\n' "$C_RED_BOLD" "$C_CYAN_BOLD" "$C_RESET"
printf '      %s▀▀▄ █▀▀ █   █▀▀ %s█   █▀▀ ▄▀  ▄▀ %s\n' "$C_RED_BOLD" "$C_CYAN_BOLD" "$C_RESET"
printf '      %s▀▀▀ ▀▀▀ ▀▀▀ ▀▀▀ %s▀▀▀ ▀▀▀ ▀▀▀ ▀▀▀%s\n' "$C_RED" "$C_CYAN" "$C_RESET"
# 40-col split red/cyan divider (42 cols with 2-space margin)
printf '  %s────────────────────%s────────────────────%s\n' "$C_RED" "$C_CYAN" "$C_RESET"
# Aligned live system stats
printf '  %sUser    %s:%s %s%s%s\n' "$C_CYAN" "$C_RED" "$C_RESET" "$C_WHITE" "$VAL_USER" "$C_RESET"
printf '  %sDevice  %s:%s %s%s%s\n' "$C_CYAN" "$C_RED" "$C_RESET" "$C_WHITE" "$VAL_DEVICE" "$C_RESET"
printf '  %sOS      %s:%s %s%s%s\n' "$C_CYAN" "$C_RED" "$C_RESET" "$C_WHITE" "$VAL_OS" "$C_RESET"
printf '  %sKernel  %s:%s %s%s%s\n' "$C_CYAN" "$C_RED" "$C_RESET" "$C_WHITE" "$VAL_KERNEL" "$C_RESET"
printf '  %sUptime  %s:%s %s%s%s\n' "$C_CYAN" "$C_RED" "$C_RESET" "$C_WHITE" "$VAL_UPTIME" "$C_RESET"
printf '  %sMemory  %s:%s %b\n'      "$C_CYAN" "$C_RED" "$C_RESET" "$VAL_MEM"
printf '  %sStorage %s:%s %s%s%s\n' "$C_CYAN" "$C_RED" "$C_RESET" "$C_WHITE" "$VAL_STORAGE" "$C_RESET"
printf '  %sLocal IP%s:%s %s%s%s\n' "$C_CYAN" "$C_RED" "$C_RESET" "$C_WHITE" "$VAL_IP" "$C_RESET"
printf '  %sPackages%s:%s %s%s%s\n' "$C_CYAN" "$C_RED" "$C_RESET" "$C_WHITE" "$VAL_PKGS" "$C_RESET"
echo ""
printf '  %b\n' "$COLOR_BAR"
echo ""
