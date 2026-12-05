# Universal Cross-Platform `welcome` Dashboard Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Refactor `Selecezz/termux-welcome` into a modular, cross-platform (Termux, Linux, macOS; Bash & Zsh) terminal welcome dashboard and `welcome` CLI with persistent user customization outside the git repository.

**Architecture:** Modular Pure Bash 3.2+ design where `welcome.sh` (symlinked globally as `welcome`) resolves its real repository directory via a POSIX symlink loop and sources four focused modules under `lib/` (`config.sh`, `banner.sh`, `platform.sh`, `render.sh`). User settings and custom avatars live under `~/.config/termux-welcome/` so `git pull --ff-only` updates never overwrite customizations.

**Tech Stack:** Bash 3.2+ (POSIX-compatible utilities: `awk`, `sed`, `tr`, `df`, `uname`), `chafa` (optional, auto-installed with built-in Unicode pixel avatar fallback), `git`.

**Spec:** `docs/superpowers/specs/2026-12-05-universal-welcome-design.md`

## Global Constraints

- All scripts (`welcome.sh`, `lib/*.sh`, `install.sh`, `tests/run_tests.sh`) must be Bash 3.2+ compatible (no `declare -A`, no `${var^^}`, no GNU-only `readlink -f`).
- Every rendered dashboard line must be `<= 56` visible columns after stripping ANSI escapes (targeting `<= 52` cols on standard layouts so `< 54` Termux mobile screens never wrap).
- `chafa` must always be invoked with `--probe=off --format symbols --symbols block --colors full --size 32x16 --animate off` (falling back without `--probe=off` only for older `chafa`).
- Persistent config lives at `${WELCOME_CONFIG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/termux-welcome}/config.env` with defaults: `DISPLAY_NAME="SELECEZZ"`, `USERNAME="$(whoami)"`, `AVATAR_PATH="$HOME/termux-welcome/avatar.jpg"`, `THEME_COLOR="cyan"`, `AUTO_UPDATE="true"`.
- Valid theme presets: `cyan`, `red`, `green`, `purple`, `yellow`, `white`.
- `install.sh` must be idempotent across `~/.bashrc` and `~/.zshrc` with zero duplicate `# >>> termux-welcome >>>` blocks, keep `~/welcome.sh` and `update-welcome` working, and never abort if `chafa` install fails.
- Startup dashboard render latency on Termux must remain `< 0.5s`.

## Review Focus

- Values containing spaces, quotes, `$`, or backticks passed to `--name`, `--user`, or `--avatar` must be safely escaped in `config.env`, must not execute commands when sourced, and must render/copy cleanly (pinned in Tasks 1 & 5).
- Invoking `welcome` through relative or chained symlinks without GNU `readlink -f` must still resolve `REPO_DIR` and load `lib/*.sh` and bundled `avatar.jpg` (pinned in Task 5).
- Missing optional tools (`chafa`, `flock`, `timeout`, `ip`, `dpkg`, `uptime -p`) or a missing avatar file must never crash or print stderr noise, rendering the built-in Unicode pixel avatar within `<= 56` cols (pinned in Tasks 3 & 4).
- Empty, lowercase, symbol-containing, or `> 12`-char `DISPLAY_NAME` values must be validated on `--name`, normalized cleanly, and rendered via the compact header fallback for `> 12` chars without exceeding 56 cols (pinned in Tasks 2 & 5).
- Repeated runs of `install.sh` across combinations of existing/missing `~/.bashrc` and `~/.zshrc` (and with `~/.local/bin` absent from `PATH`) must produce exactly one hook block per file and valid Bash/Zsh syntax (pinned in Task 6).

---

### Task 1: Test Runner Scaffold & Persistent Config Module (`lib/config.sh`)

**Files:**
- Create: `lib/config.sh`
- Create: `tests/run_tests.sh`

**Interfaces:**
- Consumes: `REPO_DIR` (optional env/global for fallback avatar resolution), `WELCOME_CONFIG_DIR` (optional override for isolated tests).
- Produces:
  - `get_config_dir()` -> prints config directory path
  - `get_config_file()` -> prints `${config_dir}/config.env`
  - `ensure_config_exists()` -> creates directory & default `config.env` if missing
  - `is_valid_theme <color>` -> returns `0` for `cyan|red|green|purple|yellow|white` (case-insensitive), `1` otherwise
  - `normalize_theme <color>` -> prints lowercase valid theme (or `cyan` if invalid)
  - `load_config()` -> creates if missing, sources `config.env`, exports/sets `DISPLAY_NAME`, `USERNAME`, `AVATAR_PATH`, `THEME_COLOR`, `AUTO_UPDATE` with safe fallbacks
  - `set_config_value <key> <value>` -> safely escapes `\`, `"`, `$`, `` ` `` and atomically updates or appends `KEY="VALUE"` in `config.env`

- [ ] **Step 1: Write failing config tests in `tests/run_tests.sh`**

Create `tests/run_tests.sh` with lightweight `assert_eq`, `assert_contains`, `assert_ok`, `assert_fail` helpers, a temp workspace per test group, and `test_config` asserting:
- First `load_config` creates `$WELCOME_CONFIG_DIR/config.env` with `DISPLAY_NAME="SELECEZZ"`, `THEME_COLOR="cyan"`, `AUTO_UPDATE="true"`, non-empty `USERNAME`, and `AVATAR_PATH`.
- `is_valid_theme` succeeds for `cyan`, `RED`, `green`, `purple`, `yellow`, `white` and fails for `magenta` / empty.
- `set_config_value DISPLAY_NAME 'A "B" $HOME `uname`'` preserves the literal string after re-running `load_config` without executing `uname` or expanding `$HOME`.
- `set_config_value` updates an existing key in place without duplicating lines or clobbering other keys.
- Partial `config.env` (missing `THEME_COLOR` and `AUTO_UPDATE`) falls back to `cyan` and `true`.

- [ ] **Step 2: Run tests to verify failure**

Run: `bash tests/run_tests.sh config`
Expected: FAIL (`lib/config.sh: No such file or directory`).

- [ ] **Step 3: Implement `lib/config.sh`**

Implement `get_config_dir`, `get_config_file`, `ensure_config_exists`, `is_valid_theme`, `normalize_theme`, `load_config`, and `set_config_value` using pure Bash 3.2 + `awk` + `tr` (atomic temp-file swap in `set_config_value`, safe escaping of `\`, `"`, `$`, `` ` ``). Default `config.env` template writes exact spec defaults (`DISPLAY_NAME="SELECEZZ"`, `USERNAME="$(whoami)"`, `AVATAR_PATH="$HOME/termux-welcome/avatar.jpg"`, `THEME_COLOR="cyan"`, `AUTO_UPDATE="true"`). In `load_config`, honor `WELCOME_AVATAR` env override if set, and fall back to `${REPO_DIR}/avatar.jpg` if the default `$HOME/termux-welcome/avatar.jpg` does not exist when cloned elsewhere.

- [ ] **Step 4: Run config tests and syntax check**

Run: `bash -n lib/config.sh tests/run_tests.sh && bash tests/run_tests.sh config`
Expected: PASS (all config assertions green).

- [ ] **Step 5: Commit**

```bash
git add lib/config.sh tests/run_tests.sh
git commit -m "feat: add persistent config module and test harness"
```

---

### Task 2: Dynamic Unicode Block-Letter Banner Generator (`lib/banner.sh`)

**Files:**
- Create: `lib/banner.sh`
- Modify: `tests/run_tests.sh`

**Interfaces:**
- Consumes: ANSI color arguments passed by caller.
- Produces:
  - `banner_glyph_row <char> <row_1_to_3>` -> prints exact 3-column glyph slice for `A-Z`, `0-9`, `-`, `_`, ` `
  - `banner_divider_width <display_name>` -> prints divider width (`40` for `<= 10` chars or fallback, `44` for 11 chars, `48` for 12 chars)
  - `render_banner <display_name> <c_left_bold> <c_right_bold> <c_left> <c_right> <c_reset>` -> prints 3-line centered two-tone block banner (for `1..12` chars) or centered styled `✦  NAME  ✦` fallback (for `> 12` chars), strictly `<= 56` visible columns on every line

- [ ] **Step 1: Add failing banner tests to `tests/run_tests.sh`**

Add `test_banner` verifying:
- `SELECEZZ` produces the exact 3 block-letter lines (`▄▀▀ █▀▀ █   █▀▀ █▀▀ █▀▀ ▀▀█ ▀▀█`, `▀▀▄ █▀▀ █   █▀▀ █   █▀▀ ▄▀  ▄▀ `, `▀▀▀ ▀▀▀ ▀▀▀ ▀▀▀ ▀▀▀ ▀▀▀ ▀▀▀ ▀▀▀`) with max visible width `<= 42`.
- Lowercase input `"dev-09_x"` uppercases cleanly and outputs 3 lines of equal visible width (`4*8 - 1 = 31` chars plus centering indent).
- Every supported glyph (`A-Z`, `0-9`, `-`, `_`, ` `) has visible width exactly `3` across all 3 rows.
- 12-character name `"ABCDEFGHIJKL"` renders in 3 rows with every line `<= 52` visible columns (`<= 56`).
- 18-character name `"SUPERLONGUSERNAME1"` uses the centered `✦` fallback header with visible width `<= 52` columns.
- Names with unsupported symbols (`"A!@#B"`) do not crash and remain `<= 56` columns.

- [ ] **Step 2: Run banner tests to verify failure**

Run: `bash tests/run_tests.sh banner`
Expected: FAIL (`lib/banner.sh` missing).

- [ ] **Step 3: Implement `lib/banner.sh`**

Implement pure Bash 3.2 `case`-statement `banner_glyph_row` for all 39 characters (`A-Z`, `0-9`, `-`, `_`, space) using `█`, `▀`, `▄` in 3×3 cells matching the existing `SELECEZZ` geometry. Implement `banner_divider_width` and `render_banner` with `tr '[:lower:]' '[:upper:]'`, two-tone split at `ceil(N/2)`, centering over the divider width (minimum 2-space left margin), and centered `✦  <NAME>  ✦` fallback truncated cleanly at 44 chars when `N > 12`.

- [ ] **Step 4: Run banner tests and syntax check**

Run: `bash -n lib/banner.sh && bash tests/run_tests.sh banner`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/banner.sh tests/run_tests.sh
git commit -m "feat: add pure-bash dynamic block-letter banner generator"
```

---

### Task 3: Cross-Platform Detection & System Collectors (`lib/platform.sh`)

**Files:**
- Create: `lib/platform.sh`
- Modify: `tests/run_tests.sh`

**Interfaces:**
- Consumes: `USERNAME` (from `lib/config.sh`), optional `WELCOME_PLATFORM_OVERRIDE` (for deterministic testing).
- Produces:
  - `detect_platform()` -> prints `termux`, `macos`, or `linux`
  - `get_hostname()` -> prints short hostname (mapping `localhost` -> `termux` on Termux; fallback `terminal`)
  - `get_user_host <username>` -> prints `<username>@<hostname>`
  - `get_device()` -> platform-appropriate device model
  - `get_os()` -> platform-appropriate OS string + arch
  - `get_kernel()` -> `uname -r | cut -d'-' -f1`
  - `get_uptime()` -> cross-platform uptime string (`uptime -p`, macOS `kern.boottime`, `uptime` fallback, `/proc/uptime`, compacted if `> 34` chars)
  - `get_memory()` -> prints `<used>G <total>G <pct>` (Linux/Termux `/proc/meminfo`, macOS `sysctl hw.memsize` + `vm_stat`) or empty
  - `get_storage()` -> prints `<used> / <total> (<pct>)` (`/data` on Termux, `/` on Linux/macOS) or `n/a`
  - `get_local_ip()` -> `ip route` / `ipconfig getifaddr` / `ifconfig` -> fallback `127.0.0.1`
  - `get_packages()` -> `<count> (<dpkg|pacman|rpm|brew|apk>)` or `n/a`

- [ ] **Step 1: Add failing platform tests to `tests/run_tests.sh`**

Add `test_platform` using temporary mock `PATH` directories (fake `getprop`, `sysctl`, `sw_vers`, `vm_stat`, `pagesize`, `ipconfig`, `dpkg`, `pacman`, `brew`, `uname`, `hostname`, `df`, `ip`, `uptime`) to verify:
- `detect_platform` detects `termux`, `macos`, and `linux`.
- Termux collectors return mocked `getprop` model/Android version, `<user>@termux` when `hostname` is `localhost`, and `dpkg` count.
- macOS collectors return mocked `hw.model`, `macOS 15.2 (arm64)`, parsed `kern.boottime` uptime, calculated RAM from mocked `sysctl` + `vm_stat`, `en0` IP via `ipconfig`, and `brew` count.
- Linux collectors parse mocked `/etc/os-release` `PRETTY_NAME` (via `WELCOME_OS_RELEASE` test hook), skip OEM placeholder DMI strings, and detect `pacman` count.
- With an empty mock `PATH` (no optional tools), every collector exits `0` without stderr and returns clean fallbacks (`127.0.0.1`, `n/a`, `unknown`).

- [ ] **Step 2: Run platform tests to verify failure**

Run: `bash tests/run_tests.sh platform`
Expected: FAIL (`lib/platform.sh` missing).

- [ ] **Step 3: Implement `lib/platform.sh`**

Implement `detect_platform` and all 10 collector helpers cleanly in Bash 3.2+. Support optional test hooks (`WELCOME_PLATFORM_OVERRIDE`, `WELCOME_OS_RELEASE`, `WELCOME_DMI_PRODUCT`, `WELCOME_MEMINFO`) defaulting to real system paths so Linux/macOS/Termux branches are 100% unit-testable on any host OS.

- [ ] **Step 4: Run platform tests and syntax check**

Run: `bash -n lib/platform.sh && bash tests/run_tests.sh platform`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/platform.sh tests/run_tests.sh
git commit -m "feat: add cross-platform Termux/Linux/macOS stat collectors"
```

---

### Task 4: Themes, Avatar Renderer, Layout & Multi-Shell PS1 (`lib/render.sh`)

**Files:**
- Create: `lib/render.sh`
- Modify: `tests/run_tests.sh`

**Interfaces:**
- Consumes: `lib/config.sh` variables (`DISPLAY_NAME`, `USERNAME`, `AVATAR_PATH`, `THEME_COLOR`), `lib/banner.sh` (`render_banner`, `banner_divider_width`), `lib/platform.sh` collectors.
- Produces:
  - `load_theme_colors <theme>` -> sets `C_LEFT`, `C_LEFT_BOLD`, `C_RIGHT`, `C_RIGHT_BOLD`, `C_WHITE`, `C_DIM`, `C_BG_BLK`, `C_RESET` (plus raw ANSI codes for `PS1`)
  - `fit_val <str>` -> truncates to max `34` chars with `…`
  - `make_mem_bar <pct>` -> 8-block `[████░░░░]` colored bar
  - `render_avatar <avatar_path>` -> renders 32×16 `chafa` TrueColor framed avatar, or crisp built-in 32-col Unicode pixel avatar fallback when `chafa` or image is unavailable
  - `render_divider <width>` -> split two-tone divider
  - `render_dashboard()` -> renders complete stacked layout (`<= 56` visible cols on every line)
  - `emit_ps1 <bash|zsh> <username> <host> <theme>` -> prints `export PS1='...'` with `\[...\]` for Bash or `%{...%}` for Zsh

- [ ] **Step 1: Add failing render tests to `tests/run_tests.sh`**

Add `test_render` verifying:
- All 6 themes (`cyan`, `red`, `green`, `purple`, `yellow`, `white`) set distinct primary/secondary ANSI codes.
- `emit_ps1 bash alice mybox cyan` contains `\[`, `alice`, `mybox`, `\w`, and evaluates cleanly in Bash (`eval` exit 0).
- `emit_ps1 zsh alice mybox purple` contains `%{`, `alice`, `mybox`, `%~`, and zero `\[` Bash escapes.
- `render_avatar` with a nonexistent path renders the built-in Unicode pixel avatar fallback with rounded borders (`╭`..`╰`) and max visible width `<= 44`.
- `render_avatar` when `chafa` is unavailable renders the built-in Unicode pixel avatar with no crash and no stderr.
- Full `render_dashboard` (both with `SELECEZZ`, 12-char name, and 18-char name) has max ANSI-stripped visible line width `<= 56` (and `<= 53` for standard names).

- [ ] **Step 2: Run render tests to verify failure**

Run: `bash tests/run_tests.sh render`
Expected: FAIL (`lib/render.sh` missing).

- [ ] **Step 3: Implement `lib/render.sh`**

Implement all 6 theme presets (`cyan` preserves the signature red/cyan look), `fit_val`, `repeat_char`, `make_mem_bar`, `render_avatar` (using `chafa --probe=off --format symbols --symbols block --colors full --size 32x16 --animate off`, with a crisp 32-col built-in colored Unicode pixel mascot fallback when `chafa` or `AVATAR_PATH` is unavailable), `render_divider`, `render_dashboard`, and `emit_ps1` (supporting both `bash` and `zsh` escaping).

- [ ] **Step 4: Run render tests and syntax check**

Run: `bash -n lib/render.sh && bash tests/run_tests.sh render`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/render.sh tests/run_tests.sh
git commit -m "feat: add theme palettes, pixel fallback avatar, dashboard renderer, and bash/zsh PS1"
```

---

### Task 5: Main `welcome.sh` CLI & Auto-Sync Engine

**Files:**
- Modify: `welcome.sh` (full refactor replacing Termux-only script)
- Modify: `tests/run_tests.sh`

**Interfaces:**
- Consumes: `lib/config.sh`, `lib/banner.sh`, `lib/platform.sh`, `lib/render.sh`.
- Produces: Executable CLI supporting:
  - `welcome` (dashboard + non-blocking background auto-update if `AUTO_UPDATE="true"` and `WELCOME_NO_AUTO_UPDATE` unset)
  - `--name|-n <text>`
  - `--user|-u <username>`
  - `--avatar|-a <image_path>`
  - `--theme|-t <color>`
  - `--update`
  - `--ps1 [bash|zsh]`
  - `--bg-update`
  - `--help|-h`

- [ ] **Step 1: Add failing CLI tests to `tests/run_tests.sh`**

Add `test_cli` (running in an isolated `WELCOME_CONFIG_DIR` with `WELCOME_NO_AUTO_UPDATE=1`) verifying:
- Invoking `welcome.sh` via a relative 2-hop symlink inside a temp dir still resolves `REPO_DIR` and renders cleanly.
- `--help` and `-h` print usage guide covering `--name`, `--user`, `--avatar`, `--theme`, `--update`, `--help` and exit `0`.
- `--name "NEO"` and `-n "NEO"` persist `DISPLAY_NAME="NEO"` in `config.env` and output the preview banner.
- `--name ""` exits non-zero with error on stderr.
- `--user "alex"` and `-u "alex"` persist `USERNAME="alex"` and show updated `alex@` prompt info.
- `--avatar "/tmp/.../my pic.PNG"` validates existence + extension, copies to `$WELCOME_CONFIG_DIR/custom_avatar.png`, cleans up prior `custom_avatar.*`, updates `AVATAR_PATH`, and previews the avatar; missing file or `.txt` file fails non-zero.
- `--theme purple` and `-t red` persist `THEME_COLOR`; `--theme neon` fails non-zero.
- `--ps1 bash` and `--ps1 zsh` emit shell-appropriate `export PS1=...` reflecting updated `USERNAME` and `THEME_COLOR`.
- Unknown flag `--bogus` fails non-zero with stderr message.

- [ ] **Step 2: Run CLI tests to verify failure**

Run: `bash tests/run_tests.sh cli`
Expected: FAIL (existing `welcome.sh` does not support `--name`/`--user`/`--avatar`/`--theme`/`--help`).

- [ ] **Step 3: Refactor `welcome.sh`**

Replace `welcome.sh` with the clean modular entrypoint:
- POSIX `resolve_repo_dir` using `while [ -L "$src" ]` symlink-following loop (resolving both relative and absolute symlinks without GNU `readlink -f`).
- Sources `lib/config.sh`, `lib/banner.sh`, `lib/platform.sh`, `lib/render.sh`.
- Implements `run_bg_update` (checks `AUTO_UPDATE == "true"`, uses `timeout`/`gtimeout` and `flock` only when available, silent non-blocking subshell) and `run_fg_update` (`--update`).
- Implements all CLI subcommands cleanly with input validation, custom avatar copy/cleanup (`custom_avatar.<lowercase_ext>`), immediate previews, and `--help` output.

- [ ] **Step 4: Run CLI tests and syntax check**

Run: `bash -n welcome.sh && bash tests/run_tests.sh cli`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add welcome.sh tests/run_tests.sh
git commit -m "feat: refactor welcome.sh into cross-platform modular CLI"
```

---

### Task 6: Cross-Platform Installer & Bash/Zsh Hook Manager (`install.sh`)

**Files:**
- Modify: `install.sh`
- Modify: `tests/run_tests.sh`

**Interfaces:**
- Consumes: `welcome.sh`, `WELCOME_SKIP_PKG_INSTALL` (optional test flag), `WELCOME_BIN_DIR` (optional test override), `HOME`, `SHELL`, `PREFIX`.
- Produces:
  - Installs `chafa` via `pkg`, `apt-get`, `pacman`, or `brew` (non-fatal if absent/fails).
  - Installs global `welcome` symlink into `$PREFIX/bin/welcome` (Termux), `/usr/local/bin/welcome` (if writable), or `~/.local/bin/welcome` (fallback), plus backwards-compatible `~/welcome.sh`.
  - Automatically detects and idempotently updates `~/.bashrc` and/or `~/.zshrc` with `# >>> termux-welcome >>> ... # <<< termux-welcome <<<` containing PATH setup (when needed), `update-welcome` alias, live-PS1 `welcome()` wrapper function, non-blocking background auto-update, interactive `welcome` render, and shell-specific `PS1` load.
  - Creates `~/.hushlogin`.

- [ ] **Step 1: Add failing installer tests to `tests/run_tests.sh`**

Add `test_install` using a sandboxed fake `HOME` (with `WELCOME_SKIP_PKG_INSTALL=1`, `WELCOME_NO_AUTO_UPDATE=1`) verifying:
- When both `~/.bashrc` and `~/.zshrc` exist, running `install.sh` installs `welcome` symlink, updates BOTH files with exactly one `# >>> termux-welcome >>>` block each, writes `--ps1 bash` in `.bashrc` and `--ps1 zsh` in `.zshrc`, adds `~/.local/bin` to `PATH` when installed there, and creates `~/.hushlogin`.
- Running `install.sh` a second time leaves exactly one `# >>> termux-welcome >>>` and one `# <<< termux-welcome <<<` in both files (zero duplicates, no growing blank lines).
- Generated `.bashrc` snippet passes `bash -n`.
- When `SHELL=/bin/zsh` and neither rc file exists, `install.sh` creates and populates `~/.zshrc`.
- Installed `welcome --help` executes cleanly via the installed symlink.

- [ ] **Step 2: Run installer tests to verify failure**

Run: `bash tests/run_tests.sh install`
Expected: FAIL (old `install.sh` only handles Termux + `.bashrc`).

- [ ] **Step 3: Refactor `install.sh`**

Implement cross-platform `install_chafa`, `select_bin_dir`, `upsert_rc_block` (portable Bash 3.2 + `awk` idempotent block replacement without GNU `sed -i`), multi-shell detection for `~/.bashrc` and `~/.zshrc`, live-PS1 `welcome()` wrapper function in rc block, `~/.hushlogin`, and final dashboard preview.

- [ ] **Step 4: Run full test suite and syntax checks**

Run: `bash -n install.sh welcome.sh lib/*.sh && bash tests/run_tests.sh`
Expected: PASS (all test groups green).

- [ ] **Step 5: Commit**

```bash
git add install.sh tests/run_tests.sh
git commit -m "feat: add cross-platform install.sh for Termux, Linux, macOS, Bash, and Zsh"
```

---

### Task 7: Docs, Skill Sync, Live Terminal Verification & Push

**Files:**
- Modify: `README.md`
- Modify: `.agents/skills/termux-welcome/SKILL.md`
- Modify: `/data/data/com.termux/files/home/.gemini/config/skills/termux-welcome/SKILL.md`

- [ ] **Step 1: Update `README.md`**

Rewrite `README.md` with:
- Universal cross-platform overview (Termux, Ubuntu/Debian/Kali, Arch Linux, macOS; Bash & Zsh).
- Copy-paste one-line install command.
- CLI customization examples (`welcome --name`, `welcome --user`, `welcome --avatar`, `welcome --theme`, `welcome --update`, `welcome --help`).
- `~/.config/termux-welcome/config.env` reference and auto-update behavior.

- [ ] **Step 2: Update installed & repo `SKILL.md`**

Sync `.agents/skills/termux-welcome/SKILL.md` and `/data/data/com.termux/files/home/.gemini/config/skills/termux-welcome/SKILL.md` to document the new modular layout (`lib/*.sh`), `config.env`, global `welcome` CLI commands, Bash/Zsh hooks, and updated verification commands (`tests/run_tests.sh`, width check `<= 56`, latency `< 0.5s`).

- [ ] **Step 3: Run live verification & terminal CLI checks**

1. Run full automated test suite: `bash tests/run_tests.sh`
2. Run real `bash install.sh` twice and verify idempotency in `~/.bashrc` and that `command -v welcome` resolves to `$PREFIX/bin/welcome`.
3. Test live CLI flags in the terminal (backing up and restoring `~/.config/termux-welcome/` if needed, or testing in terminal then setting clean defaults):
   - `welcome --help`
   - `welcome --name "CYBER"`
   - `welcome --user "selecezz"`
   - `welcome --avatar ~/termux-welcome/avatar.jpg`
   - `welcome --theme cyan`
   - Restore `DISPLAY_NAME="SELECEZZ"` and `AVATAR_PATH="$HOME/termux-welcome/avatar.jpg"` (or keep clean defaults).
4. Verify max visible line width (`<= 56` and `< 54` for default layout):
   ```bash
   WELCOME_NO_AUTO_UPDATE=1 welcome | sed -E $'s/\033\\[[0-9;?]*[ -/]*[@-~]//g' | awk '{ if (length($0) > max) max=length($0) } END { print "Max width:", max }'
   ```
5. Verify startup latency (`< 0.5s`):
   ```bash
   time WELCOME_NO_AUTO_UPDATE=1 welcome >/dev/null
   ```

- [ ] **Step 4: Commit all changes and push to `origin main`**

```bash
git add docs/ README.md .agents/skills/termux-welcome/SKILL.md
git status
git commit -m "docs: update README, skill runbook, design spec, and implementation plan"
git push origin main
```

Expected: Clean working tree, all tests passing, and `origin/main` updated.
