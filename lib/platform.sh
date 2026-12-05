#!/usr/bin/env bash
# lib/platform.sh - Cross-platform OS detection and system info collectors (Termux, Linux, macOS)

detect_platform() {
    if [[ -n "${WELCOME_PLATFORM_OVERRIDE:-}" ]]; then
        printf '%s' "$WELCOME_PLATFORM_OVERRIDE"
        return 0
    fi
    if [[ -n "${_WELCOME_PLATFORM_CACHE:-}" ]]; then
        printf '%s' "$_WELCOME_PLATFORM_CACHE"
        return 0
    fi
    local plat="linux"
    if [[ -n "${TERMUX_VERSION:-}" ]] || [[ "${PREFIX:-}" == *com.termux* ]]; then
        plat="termux"
    else
        local os_s=""
        os_s=$(uname -s 2>/dev/null || true)
        case "$os_s" in
            Darwin)
                plat="macos"
                ;;
            *)
                if command -v getprop >/dev/null 2>&1 && [[ -d "/data/data/com.termux" ]]; then
                    plat="termux"
                fi
                ;;
        esac
    fi
    _WELCOME_PLATFORM_CACHE="$plat"
    printf '%s' "$plat"
}

get_hostname() {
    local plat=""
    plat="$(detect_platform)"
    local host=""
    if command -v hostname >/dev/null 2>&1; then
        host=$(hostname -s 2>/dev/null || hostname 2>/dev/null || true)
    fi
    if [[ -z "$host" ]] && command -v uname >/dev/null 2>&1; then
        host=$(uname -n 2>/dev/null || true)
    fi
    # Strip domain suffix if present
    host="${host%%.*}"
    if [[ "$plat" == "termux" && ( -z "$host" || "$host" == "localhost" ) ]]; then
        printf 'termux'
        return 0
    fi
    [[ -n "$host" ]] && printf '%s' "$host" || printf 'terminal'
}

get_user_host() {
    local user="${1:-${USERNAME:-$(whoami 2>/dev/null || echo user)}}"
    printf '%s@%s' "$user" "$(get_hostname)"
}

get_device() {
    local plat=""
    plat="$(detect_platform)"
    local model=""

    case "$plat" in
        termux)
            if command -v getprop >/dev/null 2>&1; then
                model=$(getprop ro.product.model 2>/dev/null || true)
            fi
            [[ -n "$model" ]] && printf '%s' "$model" || printf 'Android'
            ;;
        macos)
            if command -v sysctl >/dev/null 2>&1; then
                model=$(sysctl -n hw.model 2>/dev/null || true)
            fi
            [[ -n "$model" ]] && printf '%s' "$model" || printf 'Mac'
            ;;
        *)
            local dmi_file="${WELCOME_DMI_PRODUCT:-/sys/devices/virtual/dmi/id/product_name}"
            local dt_file="${WELCOME_DT_MODEL:-/proc/device-tree/model}"
            if [[ -r "$dmi_file" ]]; then
                IFS= read -r model < "$dmi_file" 2>/dev/null || true
                case "$model" in
                    ""|"To Be Filled By O.E.M."|"System Product Name"|"Default string"|"Not Specified"|"None")
                        model=""
                        ;;
                esac
            fi
            if [[ -z "$model" && -r "$dt_file" ]]; then
                model=$(tr -d '\0\r\n' < "$dt_file" 2>/dev/null || true)
            fi
            if [[ -z "$model" ]] && command -v uname >/dev/null 2>&1; then
                model=$(uname -n 2>/dev/null || true)
            fi
            [[ -n "$model" ]] && printf '%s' "$model" || printf 'Linux'
            ;;
    esac
}

get_os() {
    local plat=""
    plat="$(detect_platform)"
    local arch=""
    arch=$(uname -m 2>/dev/null || echo "unknown")

    case "$plat" in
        termux)
            local ver=""
            if command -v getprop >/dev/null 2>&1; then
                ver=$(getprop ro.build.version.release 2>/dev/null || true)
            fi
            if [[ -n "$ver" ]]; then
                printf 'Android %s (%s)' "$ver" "$arch"
            else
                printf 'Android (%s)' "$arch"
            fi
            ;;
        macos)
            local mver=""
            if command -v sw_vers >/dev/null 2>&1; then
                mver=$(sw_vers -productVersion 2>/dev/null || true)
            fi
            if [[ -n "$mver" ]]; then
                printf 'macOS %s (%s)' "$mver" "$arch"
            else
                printf 'macOS (%s)' "$arch"
            fi
            ;;
        *)
            local os_rel="${WELCOME_OS_RELEASE:-/etc/os-release}"
            local pretty=""
            if [[ -r "$os_rel" ]]; then
                local line=""
                while IFS= read -r line; do
                    case "$line" in
                        PRETTY_NAME=*)
                            pretty="${line#PRETTY_NAME=}"
                            pretty="${pretty#\"}"
                            pretty="${pretty%\"}"
                            pretty="${pretty#\'}"
                            pretty="${pretty%\'}"
                            break
                            ;;
                    esac
                done < "$os_rel"
            fi
            if [[ -n "$pretty" ]]; then
                printf '%s (%s)' "$pretty" "$arch"
            else
                printf 'Linux (%s)' "$arch"
            fi
            ;;
    esac
}

get_kernel() {
    local kern=""
    if command -v uname >/dev/null 2>&1; then
        kern=$(uname -r 2>/dev/null || true)
        kern="${kern%%-*}"
    fi
    [[ -n "$kern" ]] && printf '%s' "$kern" || printf 'unknown'
}

_format_elapsed_secs() {
    local secs="$1"
    if (( secs < 60 )); then
        printf '<1m'
        return 0
    fi
    local d=$(( secs / 86400 ))
    local h=$(( (secs % 86400) / 3600 ))
    local m=$(( (secs % 3600) / 60 ))
    local out=""
    (( d > 0 )) && out="${d}d"
    if (( h > 0 )); then
        [[ -n "$out" ]] && out="${out} "
        out="${out}${h}h"
    fi
    if (( m > 0 || (d == 0 && h == 0) )); then
        [[ -n "$out" ]] && out="${out} "
        out="${out}${m}m"
    fi
    printf '%s' "$out"
}

get_uptime() {
    local plat=""
    plat="$(detect_platform)"
    local up=""

    if command -v uptime >/dev/null 2>&1; then
        up=$(uptime -p 2>/dev/null || true)
        if [[ -n "$up" ]]; then
            up="${up#up }"
        fi
    fi

    if [[ -z "$up" && "$plat" == "macos" ]] && command -v sysctl >/dev/null 2>&1 && command -v date >/dev/null 2>&1; then
        local boot_line="" boot_sec="" now_sec=""
        boot_line=$(sysctl -n kern.boottime 2>/dev/null || true)
        boot_sec=$(printf '%s' "$boot_line" | awk '{for(i=1;i<=NF;i++) if($i=="sec"){gsub(/[^0-9]/,"",$(i+2)); print $(i+2); exit}}')
        if [[ -z "$boot_sec" ]]; then
            boot_sec=$(printf '%s' "$boot_line" | sed -E 's/.*sec[[:space:]]*=[[:space:]]*([0-9]+).*/\1/' 2>/dev/null || true)
        fi
        now_sec=$(date +%s 2>/dev/null || true)
        if [[ "$boot_sec" =~ ^[0-9]+$ && "$now_sec" =~ ^[0-9]+$ ]] && (( now_sec >= boot_sec )); then
            up=$(_format_elapsed_secs $(( now_sec - boot_sec )))
        fi
    fi

    if [[ -z "$up" ]] && command -v uptime >/dev/null 2>&1; then
        up=$(uptime 2>/dev/null | awk -F'up ' '{split($2, a, ",[[:space:]]*([0-9]+ user|load average)"); gsub(/^[[:space:]]+|[[:space:],]+$/, "", a[1]); print a[1]}' 2>/dev/null || true)
    fi

    local proc_up="${WELCOME_PROC_UPTIME:-/proc/uptime}"
    if [[ -z "$up" && -r "$proc_up" ]]; then
        local secs_raw=""
        IFS=' .' read -r secs_raw _ < "$proc_up" 2>/dev/null || true
        if [[ "$secs_raw" =~ ^[0-9]+$ ]]; then
            up=$(_format_elapsed_secs "$secs_raw")
        fi
    fi

    [[ -z "$up" ]] && up="unknown"
    if (( ${#up} > 34 )) && command -v sed >/dev/null 2>&1; then
        up=$(printf '%s' "$up" | sed -E 's/ weeks?/w/g; s/ days?/d/g; s/ hours?/h/g; s/ minutes?/m/g; s/,//g')
    fi
    printf '%s' "$up"
}

get_memory() {
    local plat=""
    plat="$(detect_platform)"

    if [[ "$plat" == "macos" ]]; then
        if command -v sysctl >/dev/null 2>&1 && command -v vm_stat >/dev/null 2>&1; then
            local total_bytes="" page_size=""
            total_bytes=$(sysctl -n hw.memsize 2>/dev/null || true)
            if command -v pagesize >/dev/null 2>&1; then
                page_size=$(pagesize 2>/dev/null || true)
            fi
            if [[ -n "$total_bytes" ]]; then
                vm_stat 2>/dev/null | awk -v total_b="$total_bytes" -v ps="$page_size" '
                    /page size of [0-9]+ bytes/ && (ps == "" || ps == 0) {
                        for (i=1; i<=NF; i++) {
                            if ($i == "of" && $(i+1) ~ /^[0-9]+$/) { ps = $(i+1); break }
                        }
                    }
                    /^Pages active:/                { gsub(/[^0-9]/, "", $NF); active = $NF }
                    /^Pages wired down:/            { gsub(/[^0-9]/, "", $NF); wired  = $NF }
                    /^Pages occupied by compressor:/{ gsub(/[^0-9]/, "", $NF); comp   = $NF }
                    END {
                        if (ps == "" || ps == 0) ps = 4096
                        if (total_b > 0) {
                            used_b = (active + wired + comp) * ps
                            if (used_b > total_b) used_b = total_b
                            pct = int((used_b * 100) / total_b + 0.5)
                            if (pct < 0) pct = 0
                            if (pct > 100) pct = 100
                            printf "%.1fG %.1fG %d", used_b / 1073741824, total_b / 1073741824, pct
                        }
                    }
                '
            fi
        fi
        return 0
    fi

    local meminfo="${WELCOME_MEMINFO:-/proc/meminfo}"
    if [[ -r "$meminfo" ]] && command -v awk >/dev/null 2>&1; then
        awk '
            /^MemTotal:/     { total = $2 }
            /^MemAvailable:/ { avail = $2; has_avail = 1 }
            /^MemFree:/      { mfree = $2 }
            /^Buffers:/      { bufs  = $2 }
            /^Cached:/       { cache = $2 }
            END {
                if (total > 0) {
                    if (!has_avail) avail = mfree + bufs + cache
                    used = total - avail
                    if (used < 0) used = 0
                    pct = int((used * 100) / total + 0.5)
                    if (pct < 0) pct = 0
                    if (pct > 100) pct = 100
                    printf "%.1fG %.1fG %d", used / 1048576, total / 1048576, pct
                }
            }
        ' "$meminfo"
    fi
}

get_storage() {
    local plat=""
    plat="$(detect_platform)"
    local target="/"
    [[ "$plat" == "termux" ]] && target="/data"

    local out=""
    if command -v df >/dev/null 2>&1 && command -v awk >/dev/null 2>&1; then
        out=$(df -Ph "$target" 2>/dev/null | awk 'NR==2 {printf "%s / %s (%s)", $3, $2, $5}')
        if [[ -z "$out" ]]; then
            out=$(df -h "$target" 2>/dev/null | awk 'NR>1' | tr '\n' ' ' | awk '{for(i=1;i<=NF;i++) if($i ~ /^[0-9]+%$/) {printf "%s / %s (%s)", $(i-2), $(i-3), $i; exit}}')
        fi
    fi
    [[ -n "$out" ]] && printf '%s' "$out" || printf 'n/a'
}

get_local_ip() {
    local plat=""
    plat="$(detect_platform)"
    local ip_addr=""

    if [[ "$plat" == "macos" ]]; then
        if command -v ipconfig >/dev/null 2>&1; then
            ip_addr=$(ipconfig getifaddr en0 2>/dev/null || true)
            [[ -z "$ip_addr" ]] && ip_addr=$(ipconfig getifaddr en1 2>/dev/null || true)
            if [[ -z "$ip_addr" ]] && command -v route >/dev/null 2>&1; then
                local iface=""
                iface=$(route -n get default 2>/dev/null | awk '/interface:/ {print $2; exit}')
                [[ -n "$iface" ]] && ip_addr=$(ipconfig getifaddr "$iface" 2>/dev/null || true)
            fi
        fi
    fi

    if [[ -z "$ip_addr" ]] && command -v ip >/dev/null 2>&1 && command -v awk >/dev/null 2>&1; then
        ip_addr=$(ip route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="src"){print $(i+1); exit}}')
        if [[ -z "$ip_addr" ]]; then
            ip_addr=$(ip route 2>/dev/null | awk '/src/ {for(i=1;i<=NF;i++) if($i=="src"){print $(i+1); exit}}')
        fi
    fi

    if [[ -z "$ip_addr" ]] && command -v ifconfig >/dev/null 2>&1 && command -v awk >/dev/null 2>&1; then
        ip_addr=$(ifconfig 2>/dev/null | awk '/inet / && $2 != "127.0.0.1" && $2 != "addr:127.0.0.1" {sub(/^addr:/, "", $2); print $2; exit}')
    fi

    [[ -n "$ip_addr" ]] && printf '%s' "$ip_addr" || printf '127.0.0.1'
}

_count_lines() {
    local c=0
    local _line=""
    while IFS= read -r _line; do
        [[ -n "$_line" ]] && c=$((c + 1))
    done
    printf '%s' "$c"
}

_count_dir_entries() {
    local dir="$1"
    local c=0
    local entry=""
    if [[ -d "$dir" ]]; then
        for entry in "$dir"/*; do
            [[ -e "$entry" ]] && c=$((c + 1))
        done
    fi
    printf '%s' "$c"
}

get_packages() {
    local plat=""
    plat="$(detect_platform)"
    local count=""

    if [[ "$plat" == "macos" ]]; then
        # Fast pure-Bash count from Homebrew Cellar/Caskroom (<5ms vs 1-3s for `brew list`)
        local brew_prefix="${HOMEBREW_PREFIX:-}"
        if [[ -z "$brew_prefix" ]]; then
            if [[ -d "/opt/homebrew/Cellar" || -d "/opt/homebrew/Caskroom" ]]; then
                brew_prefix="/opt/homebrew"
            elif [[ -d "/usr/local/Cellar" || -d "/usr/local/Caskroom" ]]; then
                brew_prefix="/usr/local"
            fi
        fi
        if [[ -z "${WELCOME_FORCE_BREW_CMD:-}" && -n "$brew_prefix" && ( -d "${brew_prefix}/Cellar" || -d "${brew_prefix}/Caskroom" ) ]]; then
            local f_cnt=0 c_cnt=0
            f_cnt=$(_count_dir_entries "${brew_prefix}/Cellar")
            c_cnt=$(_count_dir_entries "${brew_prefix}/Caskroom")
            printf '%s (brew)' $(( f_cnt + c_cnt ))
            return 0
        fi
        if command -v brew >/dev/null 2>&1; then
            local f_cnt=0 c_cnt=0
            f_cnt=$(brew list --formula 2>/dev/null | _count_lines)
            c_cnt=$(brew list --cask 2>/dev/null | _count_lines)
            count=$(( f_cnt + c_cnt ))
            printf '%s (brew)' "$count"
            return 0
        fi
    fi

    if command -v dpkg >/dev/null 2>&1; then
        # Fast direct read of dpkg status DB when available (~5ms vs ~200ms for `dpkg -l`)
        local dpkg_status="${WELCOME_DPKG_STATUS:-}"
        if [[ -z "$dpkg_status" && -z "${WELCOME_PLATFORM_OVERRIDE:-}" ]]; then
            if [[ -r "${PREFIX:-}/var/lib/dpkg/status" ]]; then
                dpkg_status="${PREFIX}/var/lib/dpkg/status"
            elif [[ -r "/var/lib/dpkg/status" ]]; then
                dpkg_status="/var/lib/dpkg/status"
            fi
        fi
        if [[ -n "$dpkg_status" && -r "$dpkg_status" ]] && command -v grep >/dev/null 2>&1; then
            count=$(grep -c '^Status: install ok installed$' "$dpkg_status" 2>/dev/null || echo 0)
            printf '%s (dpkg)' "$count"
            return 0
        fi
        local c=0 line=""
        while IFS= read -r line; do
            case "$line" in
                ii*) c=$((c + 1)) ;;
            esac
        done < <(dpkg -l 2>/dev/null || true)
        printf '%s (dpkg)' "$c"
        return 0
    fi

    if command -v pacman >/dev/null 2>&1; then
        count=$(pacman -Qq 2>/dev/null | _count_lines)
        printf '%s (pacman)' "$count"
        return 0
    fi

    if command -v rpm >/dev/null 2>&1; then
        count=$(rpm -qa 2>/dev/null | _count_lines)
        printf '%s (rpm)' "$count"
        return 0
    fi

    if command -v apk >/dev/null 2>&1; then
        count=$(apk info 2>/dev/null | _count_lines)
        printf '%s (apk)' "$count"
        return 0
    fi

    if command -v brew >/dev/null 2>&1; then
        count=$(brew list 2>/dev/null | _count_lines)
        printf '%s (brew)' "$count"
        return 0
    fi

    printf 'n/a'
}
