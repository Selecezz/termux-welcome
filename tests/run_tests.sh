#!/usr/bin/env bash
# tests/run_tests.sh - Cross-platform Bash 3.2+ test suite for welcome

set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

PASS_COUNT=0
FAIL_COUNT=0

# Ensure UTF-8 locale so ${#line} counts Unicode code points accurately
if locale -a 2>/dev/null | grep -qiE '^C\.UTF-?8$'; then
    export LC_ALL="C.UTF-8"
elif locale -a 2>/dev/null | grep -qiE '^en_US\.UTF-?8$'; then
    export LC_ALL="en_US.UTF-8"
fi

pass() {
    PASS_COUNT=$((PASS_COUNT + 1))
    printf '  [PASS] %s\n' "$1"
}

fail() {
    FAIL_COUNT=$((FAIL_COUNT + 1))
    printf '  [FAIL] %s\n' "$1" >&2
}

assert_eq() {
    local actual="$1"
    local expected="$2"
    local label="$3"
    if [[ "$actual" == "$expected" ]]; then
        pass "$label"
    else
        fail "$label (expected: [$expected], got: [$actual])"
    fi
}

assert_contains() {
    local haystack="$1"
    local needle="$2"
    local label="$3"
    case "$haystack" in
        *"$needle"*) pass "$label" ;;
        *) fail "$label (missing [$needle])" ;;
    esac
}

assert_not_contains() {
    local haystack="$1"
    local needle="$2"
    local label="$3"
    case "$haystack" in
        *"$needle"*) fail "$label (unexpectedly contained [$needle])" ;;
        *) pass "$label" ;;
    esac
}

assert_le() {
    local actual="$1"
    local limit="$2"
    local label="$3"
    if (( actual <= limit )); then
        pass "$label (${actual} <= ${limit})"
    else
        fail "$label (${actual} > ${limit})"
    fi
}

strip_ansi() {
    sed -E $'s/\033\\[[0-9;?]*[ -/]*[@-~]//g'
}

max_visible_width() {
    local max=0
    local line=""
    local clean=""
    local len=0
    while IFS= read -r line; do
        clean=$(printf '%s' "$line" | strip_ansi)
        len=${#clean}
        if (( len > max )); then
            max=$len
        fi
    done
    printf '%s' "$max"
}

test_config() {
    echo "=== Task 1: lib/config.sh ==="
    if [[ ! -f "${REPO_ROOT}/lib/config.sh" ]]; then
        fail "lib/config.sh exists"
        return 1
    fi

    local tmpdir=""
    tmpdir=$(mktemp -d)
    # shellcheck disable=SC1091
    source "${REPO_ROOT}/lib/config.sh"

    local REPO_DIR="$REPO_ROOT"
    local WELCOME_CONFIG_DIR="${tmpdir}/cfg"
    unset WELCOME_AVATAR

    # Auto-creation on first run
    load_config
    if [[ -f "${WELCOME_CONFIG_DIR}/config.env" ]]; then
        pass "auto-creates config.env on first run"
    else
        fail "auto-creates config.env on first run"
    fi
    assert_eq "$DISPLAY_NAME" "SELECEZZ" "default DISPLAY_NAME is SELECEZZ"
    assert_eq "$THEME_COLOR" "cyan" "default THEME_COLOR is cyan"
    assert_eq "$AUTO_UPDATE" "true" "default AUTO_UPDATE is true"
    if [[ -n "$USERNAME" ]]; then
        pass "default USERNAME is non-empty ($USERNAME)"
    else
        fail "default USERNAME is non-empty"
    fi
    if [[ -n "$AVATAR_PATH" ]]; then
        pass "default AVATAR_PATH is non-empty"
    else
        fail "default AVATAR_PATH is non-empty"
    fi

    # Theme validation
    local t=""
    for t in cyan RED green purple yellow white; do
        if is_valid_theme "$t"; then
            pass "is_valid_theme accepts $t"
        else
            fail "is_valid_theme accepts $t"
        fi
    done
    if is_valid_theme "magenta"; then
        fail "is_valid_theme rejects magenta"
    else
        pass "is_valid_theme rejects magenta"
    fi
    if is_valid_theme ""; then
        fail "is_valid_theme rejects empty"
    else
        pass "is_valid_theme rejects empty"
    fi
    assert_eq "$(normalize_theme "RED")" "red" "normalize_theme lowercases RED"
    assert_eq "$(normalize_theme "invalid")" "cyan" "normalize_theme defaults invalid to cyan"

    # Safe escaping of special chars (quotes, $, backticks, backslashes)
    local tricky='A "B" $HOME `uname` \n test'
    set_config_value "DISPLAY_NAME" "$tricky"
    DISPLAY_NAME=""
    load_config
    assert_eq "$DISPLAY_NAME" "$tricky" "set_config_value safely round-trips quotes, \$, backticks, and backslashes"

    # In-place update does not duplicate keys or clobber others
    set_config_value "DISPLAY_NAME" "CYBER"
    set_config_value "THEME_COLOR" "purple"
    local name_count=""
    name_count=$(grep -c '^DISPLAY_NAME=' "${WELCOME_CONFIG_DIR}/config.env" || true)
    assert_eq "$name_count" "1" "set_config_value updates DISPLAY_NAME without duplicates"
    DISPLAY_NAME=""
    THEME_COLOR=""
    load_config
    assert_eq "$DISPLAY_NAME" "CYBER" "reloaded DISPLAY_NAME is CYBER"
    assert_eq "$THEME_COLOR" "purple" "reloaded THEME_COLOR is purple"
    assert_eq "$AUTO_UPDATE" "true" "unrelated AUTO_UPDATE preserved"

    # Partial config fallback defaults
    cat > "${WELCOME_CONFIG_DIR}/config.env" <<'EOF'
DISPLAY_NAME="PARTIAL"
EOF
    DISPLAY_NAME=""
    THEME_COLOR=""
    AUTO_UPDATE=""
    USERNAME=""
    load_config
    assert_eq "$DISPLAY_NAME" "PARTIAL" "partial config keeps DISPLAY_NAME"
    assert_eq "$THEME_COLOR" "cyan" "partial config falls back THEME_COLOR to cyan"
    assert_eq "$AUTO_UPDATE" "true" "partial config falls back AUTO_UPDATE to true"
    if [[ -n "$USERNAME" ]]; then
        pass "partial config falls back USERNAME to current user"
    else
        fail "partial config falls back USERNAME"
    fi

    rm -rf "$tmpdir"
}

test_banner() {
    echo "=== Task 2: lib/banner.sh ==="
    if [[ ! -f "${REPO_ROOT}/lib/banner.sh" ]]; then
        fail "lib/banner.sh exists"
        return 1
    fi

    # shellcheck disable=SC1091
    source "${REPO_ROOT}/lib/banner.sh"

    local c_lb=$'\e[1;91m'
    local c_rb=$'\e[1;96m'
    local c_l=$'\e[91m'
    local c_r=$'\e[96m'
    local c_rst=$'\e[0m'

    # Exact SELECEZZ match
    local out=""
    out=$(render_banner "SELECEZZ" "$c_lb" "$c_rb" "$c_l" "$c_r" "$c_rst")
    local clean=""
    clean=$(printf '%s\n' "$out" | strip_ansi)
    assert_contains "$clean" "▄▀▀ █▀▀ █   █▀▀ █▀▀ █▀▀ ▀▀█ ▀▀█" "SELECEZZ row 1 matches signature block art"
    assert_contains "$clean" "▀▀▄ █▀▀ █   █▀▀ █   █▀▀ ▄▀  ▄▀ " "SELECEZZ row 2 matches signature block art"
    assert_contains "$clean" "▀▀▀ ▀▀▀ ▀▀▀ ▀▀▀ ▀▀▀ ▀▀▀ ▀▀▀ ▀▀▀" "SELECEZZ row 3 matches signature block art"
    assert_le "$(printf '%s\n' "$out" | max_visible_width)" 42 "SELECEZZ banner fits <= 42 cols"

    # Every supported glyph (A-Z, 0-9, -, _, space) has width 3 on all 3 rows
    local charset="ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_ "
    local idx=0
    local bad_glyphs=0
    local ch="" row=1 g=""
    while (( idx < ${#charset} )); do
        ch="${charset:$idx:1}"
        for row in 1 2 3; do
            g=$(banner_glyph_row "$ch" "$row")
            if (( ${#g} != 3 )); then
                fail "glyph '$ch' row $row width is 3 (got ${#g}: [$g])"
                bad_glyphs=$((bad_glyphs + 1))
            fi
        done
        idx=$((idx + 1))
    done
    assert_eq "$bad_glyphs" "0" "all 39 glyphs are exact 3x3 cells"

    # Lowercase + digits + symbols
    local mixed_out=""
    mixed_out=$(render_banner "dev-09_x" "$c_lb" "$c_rb" "$c_l" "$c_r" "$c_rst")
    local line_count=""
    line_count=$(printf '%s\n' "$mixed_out" | wc -l | tr -d ' ')
    assert_eq "$line_count" "3" "dev-09_x renders 3 block-letter lines"
    assert_le "$(printf '%s\n' "$mixed_out" | max_visible_width)" 42 "dev-09_x fits <= 42 cols"

    # 12-char boundary
    local max12=""
    max12=$(render_banner "ABCDEFGHIJKL" "$c_lb" "$c_rb" "$c_l" "$c_r" "$c_rst")
    line_count=$(printf '%s\n' "$max12" | wc -l | tr -d ' ')
    assert_eq "$line_count" "3" "12-char name renders 3 block-letter lines"
    assert_le "$(printf '%s\n' "$max12" | max_visible_width)" 52 "12-char banner fits <= 52 cols"
    assert_eq "$(banner_divider_width "ABCDEFGHIJKL")" "48" "12-char divider width expands to 48"

    # >12-char fallback header
    local long_out=""
    long_out=$(render_banner "SUPERLONGUSERNAME1" "$c_lb" "$c_rb" "$c_l" "$c_r" "$c_rst")
    local long_clean=""
    long_clean=$(printf '%s\n' "$long_out" | strip_ansi)
    assert_contains "$long_clean" "✦" "long name uses styled fallback header"
    assert_contains "$long_clean" "SUPERLONGUSERNAME1" "long name preserves text"
    assert_le "$(printf '%s\n' "$long_out" | max_visible_width)" 52 "long name fallback fits <= 52 cols"

    # Unsupported symbols never crash and stay within width
    local sym_out=""
    sym_out=$(render_banner "A!@#B" "$c_lb" "$c_rb" "$c_l" "$c_r" "$c_rst")
    assert_le "$(printf '%s\n' "$sym_out" | max_visible_width)" 56 "unsupported symbols stay <= 56 cols"
}

test_platform() {
    echo "=== Task 3: lib/platform.sh ==="
    if [[ ! -f "${REPO_ROOT}/lib/platform.sh" ]]; then
        fail "lib/platform.sh exists"
        return 1
    fi

    # shellcheck disable=SC1091
    source "${REPO_ROOT}/lib/platform.sh"

    local tmpdir=""
    tmpdir=$(mktemp -d)

    # 1. Mocked Termux
    local bin_t="${tmpdir}/bin_termux"
    mkdir -p "$bin_t"
    cat > "${bin_t}/getprop" <<'EOF'
#!/usr/bin/env bash
case "$1" in
    ro.product.model) echo "Pixel 9 Pro" ;;
    ro.build.version.release) echo "15" ;;
esac
EOF
    cat > "${bin_t}/hostname" <<'EOF'
#!/usr/bin/env bash
echo "localhost"
EOF
    cat > "${bin_t}/uname" <<'EOF'
#!/usr/bin/env bash
case "$1" in
    -m) echo "aarch64" ;;
    -r) echo "6.1.75-android14" ;;
    -s) echo "Linux" ;;
    -n) echo "localhost" ;;
esac
EOF
    cat > "${bin_t}/dpkg" <<'EOF'
#!/usr/bin/env bash
printf 'ii  bash 5.2\nii  chafa 1.14\nii  git 2.45\n'
EOF
    chmod +x "${bin_t}"/*

    local t_plat="" t_host="" t_dev="" t_os="" t_kern="" t_pkgs=""
    t_plat=$(WELCOME_PLATFORM_OVERRIDE="termux" detect_platform)
    t_host=$(PATH="${bin_t}:${PATH}" WELCOME_PLATFORM_OVERRIDE="termux" get_user_host "selecezz")
    t_dev=$(PATH="${bin_t}:${PATH}" WELCOME_PLATFORM_OVERRIDE="termux" get_device)
    t_os=$(PATH="${bin_t}:${PATH}" WELCOME_PLATFORM_OVERRIDE="termux" get_os)
    t_kern=$(PATH="${bin_t}:${PATH}" WELCOME_PLATFORM_OVERRIDE="termux" get_kernel)
    t_pkgs=$(PATH="${bin_t}:${PATH}" WELCOME_PLATFORM_OVERRIDE="termux" get_packages)

    assert_eq "$t_plat" "termux" "detect_platform termux"
    assert_eq "$t_host" "selecezz@termux" "Termux localhost maps to user@termux"
    assert_eq "$t_dev" "Pixel 9 Pro" "Termux get_device uses getprop model"
    assert_eq "$t_os" "Android 15 (aarch64)" "Termux get_os uses Android release + arch"
    assert_eq "$t_kern" "6.1.75" "get_kernel strips suffix"
    assert_contains "$t_pkgs" "(dpkg)" "Termux get_packages detects dpkg"

    # 2. Mocked macOS
    local bin_m="${tmpdir}/bin_macos"
    mkdir -p "$bin_m"
    local now_s=""
    now_s=$(date +%s)
    local boot_s=$(( now_s - 90061 )) # 1d 1h 1m 1s ago
    cat > "${bin_m}/uname" <<'EOF'
#!/usr/bin/env bash
case "$1" in
    -s) echo "Darwin" ;;
    -m) echo "arm64" ;;
    -r) echo "24.2.0" ;;
    -n) echo "MacBookPro.local" ;;
esac
EOF
    cat > "${bin_m}/hostname" <<'EOF'
#!/usr/bin/env bash
echo "MacBookPro"
EOF
    cat > "${bin_m}/sw_vers" <<'EOF'
#!/usr/bin/env bash
echo "15.2"
EOF
    cat > "${bin_m}/sysctl" <<EOF
#!/usr/bin/env bash
case "\$2" in
    hw.model) echo "Mac15,6" ;;
    hw.memsize) echo "17179869184" ;;
    kern.boottime) echo "{ sec = ${boot_s}, usec = 0 } Thu Dec  4 00:00:00 2026" ;;
esac
EOF
    cat > "${bin_m}/pagesize" <<'EOF'
#!/usr/bin/env bash
echo "16384"
EOF
    cat > "${bin_m}/vm_stat" <<'EOF'
#!/usr/bin/env bash
cat <<'OUT'
Mach Virtual Memory Statistics: (page size of 16384 bytes)
Pages free:                               100000.
Pages active:                             262144.
Pages inactive:                            50000.
Pages wired down:                         131072.
Pages occupied by compressor:             131072.
OUT
EOF
    cat > "${bin_m}/ipconfig" <<'EOF'
#!/usr/bin/env bash
[[ "$1" == "getifaddr" && "$2" == "en0" ]] && echo "192.168.1.42"
EOF
    cat > "${bin_m}/brew" <<'EOF'
#!/usr/bin/env bash
if [[ "$2" == "--formula" ]]; then
    printf 'chafa\ngit\nwget\n'
elif [[ "$2" == "--cask" ]]; then
    printf 'iterm2\n'
else
    printf 'chafa\ngit\nwget\niterm2\n'
fi
EOF
    cat > "${bin_m}/df" <<'EOF'
#!/usr/bin/env bash
printf 'Filesystem Size Used Avail Capacity Mounted on\n/dev/disk3s1 460Gi 120Gi 340Gi 26%% /\n'
EOF
    cat > "${bin_m}/uptime" <<'EOF'
#!/usr/bin/env bash
if [[ "${1:-}" == "-p" ]]; then exit 1; fi
echo "21:50  up 1 day,  1:01, 2 users, load averages: 1.2 1.1 1.0"
EOF
    chmod +x "${bin_m}"/*

    local m_dev="" m_os="" m_up="" m_mem="" m_ip="" m_pkgs="" m_stor="" m_host=""
    m_host=$(PATH="${bin_m}:${PATH}" WELCOME_PLATFORM_OVERRIDE="macos" get_user_host "alex")
    m_dev=$(PATH="${bin_m}:${PATH}" WELCOME_PLATFORM_OVERRIDE="macos" get_device)
    m_os=$(PATH="${bin_m}:${PATH}" WELCOME_PLATFORM_OVERRIDE="macos" get_os)
    m_up=$(PATH="${bin_m}:${PATH}" WELCOME_PLATFORM_OVERRIDE="macos" get_uptime)
    m_mem=$(PATH="${bin_m}:${PATH}" WELCOME_PLATFORM_OVERRIDE="macos" get_memory)
    m_ip=$(PATH="${bin_m}:${PATH}" WELCOME_PLATFORM_OVERRIDE="macos" get_local_ip)
    m_pkgs=$(PATH="${bin_m}:${PATH}" WELCOME_PLATFORM_OVERRIDE="macos" get_packages)
    m_stor=$(PATH="${bin_m}:${PATH}" WELCOME_PLATFORM_OVERRIDE="macos" get_storage)

    assert_eq "$m_host" "alex@MacBookPro" "macOS get_user_host uses hostname"
    assert_eq "$m_dev" "Mac15,6" "macOS get_device uses sysctl hw.model"
    assert_eq "$m_os" "macOS 15.2 (arm64)" "macOS get_os uses sw_vers + arch"
    assert_eq "$m_up" "1d 1h 1m" "macOS get_uptime computes from kern.boottime"
    assert_eq "$m_mem" "8.0G 16.0G 50" "macOS get_memory computes used/total/pct from vm_stat + memsize"
    assert_eq "$m_ip" "192.168.1.42" "macOS get_local_ip uses ipconfig getifaddr en0"
    assert_eq "$m_pkgs" "4 (brew)" "macOS get_packages counts brew formulas + casks"
    assert_eq "$m_stor" "120Gi / 460Gi (26%)" "macOS get_storage parses df -Ph /"

    # 3. Mocked Linux (Arch)
    local bin_l="${tmpdir}/bin_linux"
    mkdir -p "$bin_l"
    cat > "${tmpdir}/os-release" <<'EOF'
NAME="Arch Linux"
PRETTY_NAME="Arch Linux"
EOF
    printf 'To Be Filled By O.E.M.\n' > "${tmpdir}/dmi_oem"
    cat > "${bin_l}/uname" <<'EOF'
#!/usr/bin/env bash
case "$1" in
    -s) echo "Linux" ;;
    -m) echo "x86_64" ;;
    -r) echo "6.11.2-arch1-1" ;;
    -n) echo "archbox" ;;
esac
EOF
    cat > "${bin_l}/pacman" <<EOF
#!${BASH}
printf 'base\nbash\nchafa\ngit\nvim\n'
EOF
    cat > "${bin_l}/ip" <<'EOF'
#!/usr/bin/env bash
echo "1.1.1.1 via 10.0.0.1 dev eth0 src 10.0.0.55 uid 1000"
EOF
    chmod +x "${bin_l}"/*

    local l_os="" l_dev="" l_pkgs="" l_ip=""
    l_os=$(PATH="${bin_l}:${PATH}" WELCOME_PLATFORM_OVERRIDE="linux" WELCOME_OS_RELEASE="${tmpdir}/os-release" get_os)
    l_dev=$(PATH="${bin_l}:${PATH}" WELCOME_PLATFORM_OVERRIDE="linux" WELCOME_DMI_PRODUCT="${tmpdir}/dmi_oem" WELCOME_DT_MODEL="${tmpdir}/none" get_device)
    l_pkgs=$(PATH="${bin_l}" WELCOME_PLATFORM_OVERRIDE="linux" get_packages)
    l_ip=$(PATH="${bin_l}:${PATH}" WELCOME_PLATFORM_OVERRIDE="linux" get_local_ip)

    assert_eq "$l_os" "Arch Linux (x86_64)" "Linux get_os parses PRETTY_NAME"
    assert_eq "$l_dev" "archbox" "Linux get_device skips OEM placeholder and falls back to uname -n"
    assert_eq "$l_pkgs" "5 (pacman)" "Linux get_packages counts pacman packages"
    assert_eq "$l_ip" "10.0.0.55" "Linux get_local_ip extracts ip route src"

    # 4. Graceful fallbacks with empty PATH
    local f_ip="" f_pkgs="" f_stor="" f_up=""
    f_ip=$(PATH="" WELCOME_PLATFORM_OVERRIDE="linux" get_local_ip 2>/dev/null)
    f_pkgs=$(PATH="" WELCOME_PLATFORM_OVERRIDE="linux" get_packages 2>/dev/null)
    f_stor=$(PATH="" WELCOME_PLATFORM_OVERRIDE="linux" get_storage 2>/dev/null)
    f_up=$(PATH="" WELCOME_PLATFORM_OVERRIDE="linux" WELCOME_PROC_UPTIME="${tmpdir}/missing" get_uptime 2>/dev/null)

    assert_eq "$f_ip" "127.0.0.1" "missing network tools fall back to 127.0.0.1"
    assert_eq "$f_pkgs" "n/a" "missing package managers fall back to n/a"
    assert_eq "$f_stor" "n/a" "missing df falls back to n/a"
    assert_eq "$f_up" "unknown" "missing uptime tools fall back to unknown"

    # 5. BusyBox uptime (no 'users') & df -h header regression
    local bin_bb="${tmpdir}/bin_bb"
    mkdir -p "$bin_bb"
    cat > "${bin_bb}/uptime" <<EOF
#!${BASH}
[[ "\${1:-}" == "-p" ]] && exit 1
echo " 21:50:00 up 2 days,  3:41,  load average: 0.10, 0.05, 0.01"
EOF
    cat > "${bin_bb}/df" <<EOF
#!${BASH}
[[ "\${1:-}" == "-Ph" ]] && exit 1
printf 'Filesystem      Size  Used Avail Use%% Mounted on\n/dev/sda1        50G   12G   38G  24%% /\n'
EOF
    chmod +x "${bin_bb}"/*

    local bb_up="" bb_stor=""
    bb_up=$(PATH="${bin_bb}:${PATH}" WELCOME_PLATFORM_OVERRIDE="linux" get_uptime)
    bb_stor=$(PATH="${bin_bb}:${PATH}" WELCOME_PLATFORM_OVERRIDE="linux" get_storage)
    assert_eq "$bb_up" "2 days,  3:41" "BusyBox uptime strips load average cleanly"
    assert_eq "$bb_stor" "12G / 50G (24%)" "df -h fallback skips Use% header and extracts real row"

    rm -rf "$tmpdir"
}

test_render() {
    echo "=== Task 4: lib/render.sh ==="
    if [[ ! -f "${REPO_ROOT}/lib/render.sh" ]]; then
        fail "lib/render.sh exists"
        return 1
    fi

    # shellcheck disable=SC1091
    source "${REPO_ROOT}/lib/config.sh"
    # shellcheck disable=SC1091
    source "${REPO_ROOT}/lib/banner.sh"
    # shellcheck disable=SC1091
    source "${REPO_ROOT}/lib/platform.sh"
    # shellcheck disable=SC1091
    source "${REPO_ROOT}/lib/render.sh"

    # Theme presets
    local t="" prev=""
    for t in cyan red green purple yellow white; do
        load_theme_colors "$t"
        if [[ -n "$C_LEFT" && -n "$C_RIGHT" ]]; then
            pass "load_theme_colors sets colors for $t"
        else
            fail "load_theme_colors sets colors for $t"
        fi
    done

    # PS1 Bash (including single-quote escaping)
    local ps1_bash=""
    ps1_bash=$(emit_ps1 "bash" "o'brien" "mybox" "cyan")
    assert_contains "$ps1_bash" "export PS1=" "bash PS1 emits export PS1"
    assert_contains "$ps1_bash" '\[' "bash PS1 uses \\[ readline guards"
    assert_contains "$ps1_bash" '\w' "bash PS1 uses \\w cwd"
    if ( eval "$ps1_bash" && [[ "$PS1" == *"o'brien"* && "$PS1" == *"mybox"* ]] ); then
        pass "bash PS1 evaluates cleanly with single-quoted username"
    else
        fail "bash PS1 evaluates cleanly with single-quoted username"
    fi

    # PS1 Zsh (real ESC byte inside %{...%}, no literal \e, no \[)
    local ps1_zsh=""
    ps1_zsh=$(emit_ps1 "zsh" "o'brien" "macbook" "purple")
    assert_contains "$ps1_zsh" "%{" "zsh PS1 uses %{...%} guards"
    assert_contains "$ps1_zsh" "%~" "zsh PS1 uses %~ cwd"
    assert_not_contains "$ps1_zsh" '\[' "zsh PS1 does not contain bash \\[ guards"
    assert_not_contains "$ps1_zsh" '\e[' "zsh PS1 uses real ESC bytes instead of literal \\e["
    if ( eval "$ps1_zsh" && [[ "$PS1" == *"o'brien"* && "$PS1" == *"macbook"* ]] ); then
        pass "zsh PS1 evaluates cleanly with single-quoted username"
    else
        fail "zsh PS1 evaluates cleanly with single-quoted username"
    fi

    # Regression: Bash 3.2 compat single-quote escaping + prompt injection neutralization
    local ps1_c32=""
    ps1_c32=$( (shopt -s compat32 2>/dev/null || true; emit_ps1 "bash" "o'brien" "box" "cyan") )
    if ( eval "$ps1_c32" && [[ "$PS1" == *"o'brien"* ]] ); then
        pass "compat32 bash PS1 escapes single quotes safely"
    else
        fail "compat32 bash PS1 escapes single quotes safely"
    fi

    local ps1_inj_b="" ps1_inj_z=""
    ps1_inj_b=$(emit_ps1 "bash" '$(echo PWNED)' "host" "cyan")
    ps1_inj_z=$(emit_ps1 "zsh" '%n$(echo PWNED)' "host" "cyan")
    assert_contains "$ps1_inj_b" '\\$' "bash PS1 escapes \$ against promptvars injection"
    assert_contains "$ps1_inj_z" '%%n' "zsh PS1 escapes % prompt sequences"
    assert_contains "$ps1_inj_z" '\$' "zsh PS1 escapes \$ against PROMPT_SUBST injection"

    # Fallback pixel avatar when image missing
    load_theme_colors "cyan"
    local fb_out=""
    fb_out=$(render_avatar "/nonexistent/avatar.jpg" 2>&1)
    assert_contains "$fb_out" "╭" "fallback avatar has top rounded frame"
    assert_contains "$fb_out" "╰" "fallback avatar has bottom rounded frame"
    assert_le "$(printf '%s\n' "$fb_out" | max_visible_width)" 44 "fallback avatar fits <= 44 cols"

    # Fallback pixel avatar when chafa unavailable
    local fb_nochafa=""
    fb_nochafa=$(WELCOME_DISABLE_CHAFA=1 render_avatar "${REPO_ROOT}/avatar.jpg" 2>&1)
    assert_contains "$fb_nochafa" "╭" "no-chafa fallback renders framed pixel avatar"
    assert_le "$(printf '%s\n' "$fb_nochafa" | max_visible_width)" 44 "no-chafa fallback fits <= 44 cols"

    # Full dashboard width checks across name lengths
    local DISPLAY_NAME="SELECEZZ"
    local USERNAME="selecezz"
    local AVATAR_PATH="${REPO_ROOT}/avatar.jpg"
    local THEME_COLOR="cyan"
    local dash_default=""
    dash_default=$(render_dashboard)
    assert_le "$(printf '%s\n' "$dash_default" | max_visible_width)" 53 "default SELECEZZ dashboard fits <= 53 cols"
    assert_contains "$(printf '%s\n' "$dash_default" | strip_ansi)" "Packages" "dashboard prints all stat rows"

    DISPLAY_NAME="ABCDEFGHIJKL"
    local dash_12=""
    dash_12=$(render_dashboard)
    assert_le "$(printf '%s\n' "$dash_12" | max_visible_width)" 56 "12-char dashboard fits <= 56 cols"

    DISPLAY_NAME="SUPERLONGUSERNAME1"
    local dash_long=""
    dash_long=$(render_dashboard)
    assert_le "$(printf '%s\n' "$dash_long" | max_visible_width)" 56 "long-name dashboard fits <= 56 cols"
}

test_cli() {
    echo "=== Task 5: welcome.sh CLI ==="
    local tmpdir=""
    tmpdir=$(mktemp -d)
    local cfg_dir="${tmpdir}/cfg"

    # Relative 2-hop symlink resolution
    mkdir -p "${tmpdir}/a/b"
    ln -s "${REPO_ROOT}/welcome.sh" "${tmpdir}/a/hop1"
    ln -s "../hop1" "${tmpdir}/a/b/welcome"

    local help_out=""
    help_out=$(WELCOME_CONFIG_DIR="$cfg_dir" WELCOME_NO_AUTO_UPDATE=1 bash "${tmpdir}/a/b/welcome" --help 2>&1)
    assert_contains "$help_out" "--name" "--help lists --name"
    assert_contains "$help_out" "--user" "--help lists --user"
    assert_contains "$help_out" "--avatar" "--help lists --avatar"
    assert_contains "$help_out" "--theme" "--help lists --theme"
    assert_contains "$help_out" "--update" "--help lists --update"
    assert_contains "$help_out" "--help" "--help lists --help"

    # -h alias
    local h_out=""
    h_out=$(WELCOME_CONFIG_DIR="$cfg_dir" WELCOME_NO_AUTO_UPDATE=1 bash "${REPO_ROOT}/welcome.sh" -h 2>&1)
    assert_contains "$h_out" "--name" "-h prints usage guide"

    # --name / -n
    local name_out=""
    name_out=$(WELCOME_CONFIG_DIR="$cfg_dir" WELCOME_NO_AUTO_UPDATE=1 bash "${REPO_ROOT}/welcome.sh" --name "NEO" 2>&1)
    assert_contains "$(cat "${cfg_dir}/config.env" 2>/dev/null || true)" 'DISPLAY_NAME="NEO"' "--name persists DISPLAY_NAME"
    assert_le "$(printf '%s\n' "$name_out" | max_visible_width)" 56 "--name preview fits <= 56 cols"

    WELCOME_CONFIG_DIR="$cfg_dir" WELCOME_NO_AUTO_UPDATE=1 bash "${REPO_ROOT}/welcome.sh" -n "CYBER" >/dev/null 2>&1
    assert_contains "$(cat "${cfg_dir}/config.env" 2>/dev/null || true)" 'DISPLAY_NAME="CYBER"' "-n short flag updates DISPLAY_NAME"

    if WELCOME_CONFIG_DIR="$cfg_dir" WELCOME_NO_AUTO_UPDATE=1 bash "${REPO_ROOT}/welcome.sh" --name "" >/dev/null 2>&1; then
        fail "--name rejects empty value"
    else
        pass "--name rejects empty value"
    fi

    # --user / -u
    local user_out=""
    user_out=$(WELCOME_CONFIG_DIR="$cfg_dir" WELCOME_NO_AUTO_UPDATE=1 bash "${REPO_ROOT}/welcome.sh" --user "alex" 2>&1)
    assert_contains "$(cat "${cfg_dir}/config.env" 2>/dev/null || true)" 'USERNAME="alex"' "--user persists USERNAME"
    assert_contains "$user_out" "alex" "--user output confirms username"

    WELCOME_CONFIG_DIR="$cfg_dir" WELCOME_NO_AUTO_UPDATE=1 bash "${REPO_ROOT}/welcome.sh" -u "sam" >/dev/null 2>&1
    assert_contains "$(cat "${cfg_dir}/config.env" 2>/dev/null || true)" 'USERNAME="sam"' "-u short flag updates USERNAME"

    # --avatar / -a (path with spaces + uppercase ext + cleanup old + self-copy safety)
    local img_dir="${tmpdir}/my pics"
    mkdir -p "$img_dir"
    cp "${REPO_ROOT}/avatar.jpg" "${img_dir}/my pic.PNG"
    cp "${REPO_ROOT}/avatar.jpg" "${img_dir}/second.webp"
    printf 'not an image\n' > "${img_dir}/notes.txt"

    local av_out=""
    av_out=$(WELCOME_CONFIG_DIR="$cfg_dir" WELCOME_NO_AUTO_UPDATE=1 WELCOME_DISABLE_CHAFA=1 bash "${REPO_ROOT}/welcome.sh" --avatar "${img_dir}/my pic.PNG" 2>&1)
    if [[ -f "${cfg_dir}/custom_avatar.png" ]]; then
        pass "--avatar copies image to custom_avatar.png"
    else
        fail "--avatar copies image to custom_avatar.png"
    fi
    assert_contains "$(cat "${cfg_dir}/config.env" 2>/dev/null || true)" "custom_avatar.png" "--avatar updates AVATAR_PATH"
    assert_contains "$av_out" "╭" "--avatar previews framed avatar"

    # Re-applying the custom_avatar file to itself must not destroy it
    if WELCOME_CONFIG_DIR="$cfg_dir" WELCOME_NO_AUTO_UPDATE=1 WELCOME_DISABLE_CHAFA=1 bash "${REPO_ROOT}/welcome.sh" -a "${cfg_dir}/custom_avatar.png" >/dev/null 2>&1 && [[ -s "${cfg_dir}/custom_avatar.png" ]]; then
        pass "--avatar safely handles re-applying existing custom_avatar file"
    else
        fail "--avatar safely handles re-applying existing custom_avatar file"
    fi

    # Switching extension removes stale custom_avatar.png
    WELCOME_CONFIG_DIR="$cfg_dir" WELCOME_NO_AUTO_UPDATE=1 WELCOME_DISABLE_CHAFA=1 bash "${REPO_ROOT}/welcome.sh" --avatar "${img_dir}/second.webp" >/dev/null 2>&1
    if [[ -f "${cfg_dir}/custom_avatar.webp" && ! -f "${cfg_dir}/custom_avatar.png" ]]; then
        pass "--avatar cleans up previous custom_avatar.* file"
    else
        fail "--avatar cleans up previous custom_avatar.* file"
    fi

    if WELCOME_CONFIG_DIR="$cfg_dir" WELCOME_NO_AUTO_UPDATE=1 bash "${REPO_ROOT}/welcome.sh" --avatar "${tmpdir}/does_not_exist.jpg" >/dev/null 2>&1; then
        fail "--avatar rejects missing file"
    else
        pass "--avatar rejects missing file"
    fi

    if WELCOME_CONFIG_DIR="$cfg_dir" WELCOME_NO_AUTO_UPDATE=1 bash "${REPO_ROOT}/welcome.sh" --avatar "${img_dir}/notes.txt" >/dev/null 2>&1; then
        fail "--avatar rejects unsupported .txt extension"
    else
        pass "--avatar rejects unsupported .txt extension"
    fi

    # --theme / -t
    WELCOME_CONFIG_DIR="$cfg_dir" WELCOME_NO_AUTO_UPDATE=1 bash "${REPO_ROOT}/welcome.sh" --theme purple >/dev/null 2>&1
    assert_contains "$(cat "${cfg_dir}/config.env" 2>/dev/null || true)" 'THEME_COLOR="purple"' "--theme persists purple"
    WELCOME_CONFIG_DIR="$cfg_dir" WELCOME_NO_AUTO_UPDATE=1 bash "${REPO_ROOT}/welcome.sh" -t red >/dev/null 2>&1
    assert_contains "$(cat "${cfg_dir}/config.env" 2>/dev/null || true)" 'THEME_COLOR="red"' "-t persists red"

    if WELCOME_CONFIG_DIR="$cfg_dir" WELCOME_NO_AUTO_UPDATE=1 bash "${REPO_ROOT}/welcome.sh" --theme neon >/dev/null 2>&1; then
        fail "--theme rejects invalid color"
    else
        pass "--theme rejects invalid color"
    fi

    # --ps1 bash & zsh reflect persisted config
    local ps1_b="" ps1_z=""
    ps1_b=$(WELCOME_CONFIG_DIR="$cfg_dir" bash "${REPO_ROOT}/welcome.sh" --ps1 bash)
    ps1_z=$(WELCOME_CONFIG_DIR="$cfg_dir" bash "${REPO_ROOT}/welcome.sh" --ps1 zsh)
    assert_contains "$ps1_b" "sam" "--ps1 bash uses persisted USERNAME"
    assert_contains "$ps1_b" '\[' "--ps1 bash uses bash escaping"
    assert_contains "$ps1_z" "sam" "--ps1 zsh uses persisted USERNAME"
    assert_contains "$ps1_z" "%{" "--ps1 zsh uses zsh escaping"

    # --ps1 auto-detects Zsh from $SHELL when arg omitted
    local ps1_auto_z=""
    ps1_auto_z=$(SHELL="/bin/zsh" WELCOME_CONFIG_DIR="$cfg_dir" bash "${REPO_ROOT}/welcome.sh" --ps1)
    assert_contains "$ps1_auto_z" "%{" "--ps1 auto-detects zsh from SHELL"

    # Extra unexpected arguments fail non-zero
    if WELCOME_CONFIG_DIR="$cfg_dir" WELCOME_NO_AUTO_UPDATE=1 bash "${REPO_ROOT}/welcome.sh" --name "NEO" --theme red >/dev/null 2>&1; then
        fail "unexpected extra CLI arguments exit non-zero"
    else
        pass "unexpected extra CLI arguments exit non-zero"
    fi

    # Unknown flag fails
    if WELCOME_CONFIG_DIR="$cfg_dir" WELCOME_NO_AUTO_UPDATE=1 bash "${REPO_ROOT}/welcome.sh" --bogus >/dev/null 2>&1; then
        fail "unknown flag exits non-zero"
    else
        pass "unknown flag exits non-zero"
    fi

    rm -rf "$tmpdir"
}

test_install() {
    echo "=== Task 6: install.sh ==="
    local tmpdir=""
    tmpdir=$(mktemp -d)
    local fake_home="${tmpdir}/home1"
    mkdir -p "$fake_home"
    printf 'export EXISTING_BASH=1\n' > "${fake_home}/.bashrc"
    printf 'export EXISTING_ZSH=1\n' > "${fake_home}/.zshrc"

    # Run install.sh twice with both .bashrc and .zshrc present
    HOME="$fake_home" \
    PREFIX="" \
    SHELL="/bin/bash" \
    WELCOME_BIN_DIR="${fake_home}/.local/bin" \
    WELCOME_CONFIG_DIR="${fake_home}/.config/termux-welcome" \
    WELCOME_SKIP_PKG_INSTALL=1 \
    WELCOME_NO_AUTO_UPDATE=1 \
    WELCOME_DISABLE_CHAFA=1 \
    bash "${REPO_ROOT}/install.sh" >/dev/null 2>&1

    HOME="$fake_home" \
    PREFIX="" \
    SHELL="/bin/bash" \
    WELCOME_BIN_DIR="${fake_home}/.local/bin" \
    WELCOME_CONFIG_DIR="${fake_home}/.config/termux-welcome" \
    WELCOME_SKIP_PKG_INSTALL=1 \
    WELCOME_NO_AUTO_UPDATE=1 \
    WELCOME_DISABLE_CHAFA=1 \
    bash "${REPO_ROOT}/install.sh" >/dev/null 2>&1

    if [[ -L "${fake_home}/.local/bin/welcome" ]]; then
        pass "install.sh installs welcome symlink in bin dir"
    else
        fail "install.sh installs welcome symlink in bin dir"
    fi

    if [[ -L "${fake_home}/welcome.sh" ]]; then
        pass "install.sh keeps ~/welcome.sh compatibility symlink"
    else
        fail "install.sh keeps ~/welcome.sh compatibility symlink"
    fi

    if [[ -f "${fake_home}/.hushlogin" ]]; then
        pass "install.sh creates ~/.hushlogin"
    else
        fail "install.sh creates ~/.hushlogin"
    fi

    local b_start="" b_end="" z_start="" z_end=""
    b_start=$(grep -cF '# >>> termux-welcome >>>' "${fake_home}/.bashrc" || true)
    b_end=$(grep -cF '# <<< termux-welcome <<<' "${fake_home}/.bashrc" || true)
    z_start=$(grep -cF '# >>> termux-welcome >>>' "${fake_home}/.zshrc" || true)
    z_end=$(grep -cF '# <<< termux-welcome <<<' "${fake_home}/.zshrc" || true)

    assert_eq "$b_start" "1" "idempotent: exactly 1 start marker in .bashrc"
    assert_eq "$b_end" "1" "idempotent: exactly 1 end marker in .bashrc"
    assert_eq "$z_start" "1" "idempotent: exactly 1 start marker in .zshrc"
    assert_eq "$z_end" "1" "idempotent: exactly 1 end marker in .zshrc"

    local b_content="" z_content=""
    b_content=$(cat "${fake_home}/.bashrc")
    z_content=$(cat "${fake_home}/.zshrc")

    assert_contains "$b_content" "EXISTING_BASH=1" ".bashrc preserves existing user lines"
    assert_contains "$z_content" "EXISTING_ZSH=1" ".zshrc preserves existing user lines"
    assert_contains "$b_content" "--ps1 bash" ".bashrc uses bash PS1 mode"
    assert_contains "$z_content" "--ps1 zsh" ".zshrc uses zsh PS1 mode"
    assert_contains "$b_content" ".local/bin" ".bashrc adds ~/.local/bin to PATH"
    assert_contains "$z_content" ".local/bin" ".zshrc adds ~/.local/bin to PATH"
    assert_not_contains "$b_content" "clear &&" ".bashrc does not gate welcome behind clear &&"

    if bash -n "${fake_home}/.bashrc" 2>/dev/null; then
        pass "generated .bashrc passes bash -n syntax check"
    else
        fail "generated .bashrc passes bash -n syntax check"
    fi

    # Installed welcome binary executes --help cleanly
    local bin_help=""
    bin_help=$(HOME="$fake_home" WELCOME_CONFIG_DIR="${fake_home}/.config/termux-welcome" "${fake_home}/.local/bin/welcome" --help 2>&1)
    assert_contains "$bin_help" "--avatar" "installed welcome symlink executes --help"

    # When SHELL=/bin/zsh and neither rc file exists, creates .zshrc
    local fake_home2="${tmpdir}/home2"
    mkdir -p "$fake_home2"
    HOME="$fake_home2" \
    PREFIX="" \
    SHELL="/bin/zsh" \
    WELCOME_BIN_DIR="${fake_home2}/.local/bin" \
    WELCOME_CONFIG_DIR="${fake_home2}/.config/termux-welcome" \
    WELCOME_SKIP_PKG_INSTALL=1 \
    WELCOME_NO_AUTO_UPDATE=1 \
    WELCOME_DISABLE_CHAFA=1 \
    bash "${REPO_ROOT}/install.sh" >/dev/null 2>&1

    if [[ -f "${fake_home2}/.zshrc" && ! -f "${fake_home2}/.bashrc" ]]; then
        pass "zsh-only system creates ~/.zshrc without spurious ~/.bashrc"
    else
        fail "zsh-only system creates ~/.zshrc without spurious ~/.bashrc"
    fi

    # Regression: symlinked .bashrc preserved & mismatched marker fails safely without truncating
    local fake_home3="${tmpdir}/home3"
    mkdir -p "$fake_home3"
    printf 'export KEEP_ME=1\n' > "${tmpdir}/real_bashrc"
    ln -s "${tmpdir}/real_bashrc" "${fake_home3}/.bashrc"
    HOME="$fake_home3" PREFIX="" SHELL="/bin/bash" \
    WELCOME_BIN_DIR="${fake_home3}/.local/bin" WELCOME_CONFIG_DIR="${fake_home3}/.config/termux-welcome" \
    WELCOME_SKIP_PKG_INSTALL=1 WELCOME_NO_AUTO_UPDATE=1 WELCOME_DISABLE_CHAFA=1 \
    bash "${REPO_ROOT}/install.sh" >/dev/null 2>&1
    HOME="$fake_home3" PREFIX="" SHELL="/bin/bash" \
    WELCOME_BIN_DIR="${fake_home3}/.local/bin" WELCOME_CONFIG_DIR="${fake_home3}/.config/termux-welcome" \
    WELCOME_SKIP_PKG_INSTALL=1 WELCOME_NO_AUTO_UPDATE=1 WELCOME_DISABLE_CHAFA=1 \
    bash "${REPO_ROOT}/install.sh" >/dev/null 2>&1

    if [[ -L "${fake_home3}/.bashrc" ]]; then
        pass "install.sh preserves symlinked ~/.bashrc on re-install"
    else
        fail "install.sh preserves symlinked ~/.bashrc on re-install"
    fi

    local fake_home4="${tmpdir}/home4"
    mkdir -p "$fake_home4"
    printf '# >>> termux-welcome >>>\nexport IMPORTANT_TAIL=1\n' > "${fake_home4}/.bashrc"
    if HOME="$fake_home4" PREFIX="" SHELL="/bin/bash" \
        WELCOME_BIN_DIR="${fake_home4}/.local/bin" WELCOME_CONFIG_DIR="${fake_home4}/.config/termux-welcome" \
        WELCOME_SKIP_PKG_INSTALL=1 WELCOME_NO_AUTO_UPDATE=1 WELCOME_DISABLE_CHAFA=1 \
        bash "${REPO_ROOT}/install.sh" >/dev/null 2>&1; then
        fail "install.sh refuses rc file with unclosed marker"
    else
        pass "install.sh refuses rc file with unclosed marker"
    fi
    assert_contains "$(cat "${fake_home4}/.bashrc")" "IMPORTANT_TAIL=1" "unclosed marker does not truncate user rc file"

    rm -rf "$tmpdir"
}

run_suite() {
    local filter="${1:-all}"
    case "$filter" in
        all)
            test_config
            test_banner
            test_platform
            test_render
            test_cli
            test_install
            ;;
        config)
            test_config
            ;;
        banner)
            test_banner
            ;;
        platform)
            test_platform
            ;;
        render)
            test_render
            ;;
        cli)
            test_cli
            ;;
        install)
            test_install
            ;;
        *)
            echo "Unknown test group: $filter" >&2
            exit 1
            ;;
    esac

    echo ""
    printf 'Results: %d passed, %d failed\n' "$PASS_COUNT" "$FAIL_COUNT"
    (( FAIL_COUNT == 0 ))
}

run_suite "${1:-all}"
