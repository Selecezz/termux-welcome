#!/usr/bin/env bash
# welcome.sh - Sleek Neofetch-style Termux welcome dashboard (56-60 cols)

set -u

# Matching two-line PS1 prompt snippet (icy light-blue & crisp white):
# ╭─[selecezz@termux]-[~]
# ╰─❯
PROMPT_PS1='\[\e[38;5;117m\]╭─[\[\e[97m\]selecezz@termux\[\e[38;5;117m\]]-[\[\e[97m\]\w\[\e[38;5;117m\]]\n╰─\[\e[97m\]❯ \[\e[0m\]'

if [[ "${1:-}" == "--ps1" ]]; then
    printf "export PS1='%s'\n" "$PROMPT_PS1"
    exit 0
fi

# ANSI Palette (icy light-blue, cyan, crisp white, muted divider, black avatar bg)
C_ICE=$'\e[38;5;117m'
C_ICE_BOLD=$'\e[1;38;5;117m'
C_CYAN=$'\e[96m'
C_WHITE=$'\e[97m'
C_DIM=$'\e[38;5;240m'
C_BG_BLK=$'\e[40m'
C_RESET=$'\e[0m'

# Truncate string to keep total horizontal width <= 58 columns
# Left box (15) + gap (2) + label prefix "Packages: " (10) + max value (30) = 57 cols
fit_val() {
    local str="$1"
    local max=30
    if (( ${#str} > max )); then
        printf '%s…' "${str:0:$((max - 1))}"
    else
        printf '%s' "$str"
    fi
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
    # Compact units only if string would exceed 30 cols
    if (( ${#up} > 30 )); then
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
    (( filled > 0 )) && { printf -v f_str '%*s' "$filled" ''; f_str=${f_str// /█}; }
    (( empty > 0 ))  && { printf -v e_str '%*s' "$empty" '';  e_str=${e_str// /░}; }
    printf '%s[%s%s%s%s]%s' "$C_ICE" "$C_CYAN" "$f_str" "$C_DIM" "$e_str" "$C_ICE"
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

# --- Left Column: 15-col x 10-row Minimalist • _ • Pixel Avatar ---
AVATAR=(
    "${C_ICE}╭─────────────╮${C_RESET}"
    "${C_ICE}│${C_BG_BLK}             ${C_RESET}${C_ICE}│${C_RESET}"
    "${C_ICE}│${C_BG_BLK}             ${C_RESET}${C_ICE}│${C_RESET}"
    "${C_ICE}│${C_BG_BLK}${C_WHITE}  ▄█▄   ▄█▄  ${C_RESET}${C_ICE}│${C_RESET}"
    "${C_ICE}│${C_BG_BLK}${C_WHITE}  ▀█▀   ▀█▀  ${C_RESET}${C_ICE}│${C_RESET}"
    "${C_ICE}│${C_BG_BLK}             ${C_RESET}${C_ICE}│${C_RESET}"
    "${C_ICE}│${C_BG_BLK}${C_WHITE}    ▀▄▄▄▀    ${C_RESET}${C_ICE}│${C_RESET}"
    "${C_ICE}│${C_BG_BLK}             ${C_RESET}${C_ICE}│${C_RESET}"
    "${C_ICE}│${C_BG_BLK}             ${C_RESET}${C_ICE}│${C_RESET}"
    "${C_ICE}╰─────────────╯${C_RESET}"
)
LEFT_BLANK="               "

# --- Right Column: SELECEZZ Banner + Stats + Swatches (<= 41 cols) ---
COLOR_BAR="\e[90m███\e[31m███\e[32m███\e[33m███\e[34m███\e[35m███\e[36m███\e[97m███${C_RESET}"

RIGHT=(
    "${C_ICE_BOLD}▄▀▀ █▀▀ █   █▀▀ █▀▀ █▀▀ ▀▀█ ▀▀█${C_RESET}"
    "${C_ICE}▀▀▄ █▀▀ █   █▀▀ █   █▀▀ ▄▀  ▄▀ ${C_RESET}"
    "${C_CYAN}▀▀▀ ▀▀▀ ▀▀▀ ▀▀▀ ▀▀▀ ▀▀▀ ▀▀▀ ▀▀▀${C_RESET}"
    "${C_DIM}─────────────────────────────────────────${C_RESET}"
    "${C_ICE}User    ${C_DIM}:${C_RESET} ${C_WHITE}${VAL_USER}${C_RESET}"
    "${C_ICE}Device  ${C_DIM}:${C_RESET} ${C_WHITE}${VAL_DEVICE}${C_RESET}"
    "${C_ICE}OS      ${C_DIM}:${C_RESET} ${C_WHITE}${VAL_OS}${C_RESET}"
    "${C_ICE}Kernel  ${C_DIM}:${C_RESET} ${C_WHITE}${VAL_KERNEL}${C_RESET}"
    "${C_ICE}Uptime  ${C_DIM}:${C_RESET} ${C_WHITE}${VAL_UPTIME}${C_RESET}"
    "${C_ICE}Memory  ${C_DIM}:${C_RESET} ${VAL_MEM}"
    "${C_ICE}Storage ${C_DIM}:${C_RESET} ${C_WHITE}${VAL_STORAGE}${C_RESET}"
    "${C_ICE}Local IP${C_DIM}:${C_RESET} ${C_WHITE}${VAL_IP}${C_RESET}"
    "${C_ICE}Packages${C_DIM}:${C_RESET} ${C_WHITE}${VAL_PKGS}${C_RESET}"
    "${COLOR_BAR}"
)

# --- Render Side-by-Side ---
total_rows=${#RIGHT[@]}
(( ${#AVATAR[@]} > total_rows )) && total_rows=${#AVATAR[@]}

echo ""
for (( i=0; i<total_rows; i++ )); do
    left="${LEFT_BLANK}"
    right=""
    (( i < ${#AVATAR[@]} )) && left="${AVATAR[$i]}"
    (( i < ${#RIGHT[@]} ))  && right="${RIGHT[$i]}"
    printf '%b  %b\n' "$left" "$right"
done
echo ""
