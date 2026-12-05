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

run_suite() {
    local filter="${1:-all}"
    case "$filter" in
        all)
            test_config
            test_banner
            ;;
        config)
            test_config
            ;;
        banner)
            test_banner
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
