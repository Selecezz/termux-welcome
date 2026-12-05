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

run_suite() {
    local filter="${1:-all}"
    case "$filter" in
        all)
            test_config
            ;;
        config)
            test_config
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
