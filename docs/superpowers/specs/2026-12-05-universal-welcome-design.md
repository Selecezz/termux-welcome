# Universal Cross-Platform `welcome` Dashboard & CLI Design

**Date:** 2026-12-05  
**Repository:** `Selecezz/termux-welcome` (`~/termux-welcome`)  
**Status:** Draft (pending approval)

---

## 1. Intent & Why

Refactor `Selecezz/termux-welcome` from a single-user, Termux-only startup script into a universal, cross-platform terminal welcome dashboard and `welcome` CLI tool that works out of the box on **Termux (Android)**, **Linux (Debian/Ubuntu/Kali, Arch, Fedora/RHEL)**, and **macOS**, across both **Bash** and **Zsh**.

Any user should be able to install it with one command and customize their avatar, username, big banner display name, and accent color theme anytime via `welcome` CLI flags, with all customizations persisted safely outside the git repository so automatic `git pull` updates never overwrite them.

---

## 2. Goals, Non-Goals, and Anti-Goals

### Goals
- **Persistent user config** at `~/.config/termux-welcome/config.env`, created automatically on first run and preserved across git updates.
- **Global `welcome` CLI** with flags for `--name`/`-n`, `--user`/`-u`, `--avatar`/`-a`, `--theme`/`-t`, `--update`, `--ps1`, and `--help`/`-h`.
- **Cross-platform OS & hardware detection** for Termux, Linux, and macOS with zero crashes when optional utilities (`chafa`, `flock`, `timeout`, `ip`, `dpkg`, etc.) are absent.
- **Dynamic Unicode block-letter banner** supporting arbitrary user display names (A–Z, 0–9, `-`, `_`, spaces) with zero external font tools (`figlet`/`toilet` not required).
- **Clean multi-shell installer (`install.sh`)** supporting `~/.bashrc` and `~/.zshrc`, installing `welcome` on `PATH`, and managing idempotent startup hooks with non-blocking background auto-updates.
- **Updated docs and agent skill**: updated `README.md` with one-line install + CLI examples, plus synced `SKILL.md` in `.agents/skills/termux-welcome/SKILL.md` and `~/.gemini/config/skills/termux-welcome/SKILL.md`.

### Non-Goals
- Windows native PowerShell / `cmd.exe` support (WSL Linux works via the Linux path, not native Windows).
- Interactive TUI menus or external configuration formats (JSON/YAML/TOML); `config.env` stays simple key-value shell syntax.
- Replacing `neofetch`/`fastfetch` with dozens of optional telemetry modules; stick to the 9 curated stat rows.

### Anti-Goals (Failure Conditions)
- Wrapping or overflowing on mobile portrait Termux screens (`> 56` visible columns on any line).
- Blocking or hanging shell startup when offline, when `chafa` probes terminals, or when `git pull` times out (startup render must stay fast, `< 0.5s` on Termux).
- Overwriting user config or custom avatars during `git pull` / `welcome --update`.
- Duplicating shell hook blocks when `install.sh` is re-run.
- Using Bash 4+–only features (`declare -A`, `${var^^}`, GNU-only `readlink -f`) that break macOS's default Bash 3.2.

---

## 3. Global Constraints

- **Shell compatibility:** All runtime scripts (`welcome.sh`, `lib/*.sh`, `install.sh`) must run on **Bash 3.2+** (macOS default) through Bash 5.x (Termux/Linux). Shell rc snippets injected into `~/.bashrc` and `~/.zshrc` must be valid in both Bash and Zsh.
- **Width budget:** Every rendered output line must have `<= 56` visible columns (after stripping ANSI escapes), targeting `<= 52` columns in standard configurations so both Termux mobile screens (`< 54` cols) and desktop terminals never wrap.
- **Avatar rendering:** Use `chafa --probe=off --format symbols --symbols block --colors full --size 32x16 --animate off` (with `--probe=off` always first to avoid terminal query timeouts, falling back without `--probe=off` only for older `chafa` versions).
- **Zero mandatory runtime dependencies beyond POSIX core utilities + Bash:** `chafa` is auto-installed when possible and gracefully degrades to a built-in Unicode pixel avatar when absent.
- **Backwards compatibility:** Keep `~/welcome.sh` symlink and `update-welcome` alias working alongside the new global `welcome` command.

---

## 4. Approaches Considered

1. **Modular Pure Bash 3.2+ (`welcome.sh` + `lib/*.sh`) — Selected**
   - Entry script `welcome.sh` resolves its real repository directory via a POSIX symlink loop and sources focused modules (`lib/config.sh`, `lib/banner.sh`, `lib/platform.sh`, `lib/render.sh`).
   - *Trade-offs:* Fastest startup (`< 0.2s`), zero extra interpreter dependencies on Termux/minimal Linux/macOS, cleanly unit-testable per module. Requires avoiding Bash 4+ syntax (`declare -A`, `${var^^}`).
2. **Single-File Pure Bash (`welcome.sh`)**
   - All logic in one ~800-line file.
   - *Trade-offs:* Eliminates module sourcing, but becomes unwieldy to test and maintain as cross-platform collectors and the 38-glyph font grow.
3. **Bash Wrapper + Python 3 Engine**
   - Delegate rendering/config to a Python script.
   - *Trade-offs:* Easier string manipulation, but Termux and minimal Linux containers do not ship Python 3 by default, adding heavy install overhead and startup latency.

---

## 5. Detailed Design

### 5.1 Repository File Structure

```text
~/termux-welcome/
├── welcome.sh                  # Executable CLI & dashboard entrypoint (symlinked as `welcome`)
├── install.sh                  # Cross-platform installer & bash/zsh hook manager
├── avatar.jpg                  # Default bundled avatar image
├── lib/
│   ├── config.sh               # Config initialization, loading, safe updating, validation
│   ├── banner.sh               # Pure Bash 3.2 dynamic 3×3 Unicode block-letter renderer
│   ├── platform.sh             # Cross-platform OS detection & 9 system stat collectors
│   └── render.sh               # Theme palettes, chafa + Unicode pixel fallback, layout, PS1
├── tests/
│   └── run_tests.sh            # Self-contained Bash test suite (unit + width + sandboxed install)
├── README.md                   # Cross-platform install & CLI usage guide
└── .agents/skills/termux-welcome/SKILL.md
```

### 5.2 User Configuration System (`lib/config.sh`)

- **Location:** `${WELCOME_CONFIG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/termux-welcome}/config.env`
  - `WELCOME_CONFIG_DIR` environment override enables isolated testing without touching the user's real `~/.config`.
- **Auto-creation on first run:** If `config.env` does not exist, create the directory (`mkdir -p`) and write default values:
  ```bash
  DISPLAY_NAME="SELECEZZ"
  USERNAME="$(whoami)"
  AVATAR_PATH="$HOME/termux-welcome/avatar.jpg"
  THEME_COLOR="cyan"
  AUTO_UPDATE="true"
  ```
- **Loading (`load_config`):**
  - Call `ensure_config_exists`.
  - Source `config.env`.
  - Apply fallback defaults for any missing/empty keys (so partial or hand-edited files still work):
    - `DISPLAY_NAME="${DISPLAY_NAME:-SELECEZZ}"`
    - `USERNAME="${USERNAME:-$(whoami 2>/dev/null || echo user)}"`
    - `AVATAR_PATH="${WELCOME_AVATAR:-${AVATAR_PATH:-${REPO_DIR}/avatar.jpg}}"` (note: if default `$HOME/termux-welcome/avatar.jpg` is missing because the repo was cloned elsewhere, fall back to `${REPO_DIR}/avatar.jpg` unless the user explicitly set a custom path).
    - `THEME_COLOR="${THEME_COLOR:-cyan}"` (if unrecognized, fall back to `cyan`).
    - `AUTO_UPDATE="${AUTO_UPDATE:-true}"`
- **Safe Persistence (`set_config_value KEY VALUE`):**
  - Escapes `\`, `"`, `$`, and `` ` `` in `VALUE` before writing `KEY="ESCAPED_VALUE"` so arbitrary usernames, names, or paths with spaces/quotes never execute code when sourced.
  - Updates the existing `KEY=...` line in place via atomic temp file + `mv`, or appends if missing (never truncating other settings or comments).
- **Theme Validation (`is_valid_theme`):**
  - Valid values (case-insensitive input normalized to lowercase): `cyan`, `red`, `green`, `purple`, `yellow`, `white`.

### 5.3 CLI Interface (`welcome.sh`)

Global command `welcome` (symlinked to `welcome.sh`). Resolves `REPO_DIR` using a POSIX `while [ -L "$src" ]` symlink-following loop (handling relative symlink targets without GNU `readlink -f`).

| Command / Flag | Behavior |
|---|---|
| `welcome` | Loads config, triggers silent non-blocking auto-update (unless `WELCOME_NO_AUTO_UPDATE=1` or `AUTO_UPDATE != "true"`), renders full dashboard. |
| `welcome --name "TEXT"` / `-n "TEXT"` | Validates non-empty argument, saves `DISPLAY_NAME`, prints confirmation, immediately previews the new big banner (with divider). Warns if > 12 chars (triggers compact styled fallback). |
| `welcome --user "USER"` / `-u "USER"` | Validates non-empty argument (rejects newlines), saves `USERNAME`, prints confirmation + live `PS1` preview; when invoked via the installed shell wrapper, immediately refreshes `PS1` in the current shell. |
| `welcome --avatar /path/to/img` / `-a /path/to/img` | Validates file exists (`-f`) and has supported extension (`.jpg`, `.jpeg`, `.png`, `.webp`, `.gif`, case-insensitive). Removes old `${CONFIG_DIR}/custom_avatar.*`, copies file to `${CONFIG_DIR}/custom_avatar.<ext>`, updates `AVATAR_PATH`, and immediately previews the rendered avatar frame. |
| `welcome --theme <color>` / `-t <color>` | Validates color against `cyan\|red\|green\|purple\|yellow\|white`, updates `THEME_COLOR`, prints confirmation, previews theme banner/colors, and triggers shell wrapper `PS1` refresh. |
| `welcome --update` | Runs foreground `git -C "$REPO_DIR" pull --ff-only` (using `flock -w 5` if available), refreshes dashboard preview. Never modifies `~/.config/termux-welcome/`. |
| `welcome --ps1 [bash\|zsh]` | Emits `export PS1='...'` using current `USERNAME`, host, and `THEME_COLOR` with shell-appropriate non-printing guards (`\[...\]` for `bash`, `%{...%}` for `zsh`; defaults to `bash`). |
| `welcome --bg-update` | Internal helper used by shell hooks: checks `AUTO_UPDATE="true"` from `config.env` and runs silent 3-second timeout `git -C "$REPO_DIR" pull --ff-only --quiet` in background (using `timeout` / `gtimeout` and `flock` only when present). |
| `welcome --help` / `-h` | Prints clean formatted usage guide with all flags, theme presets, config path, and copy-paste examples. |

- Unknown flags or missing required flag values print an actionable error to `stderr` and exit with status `1`.

### 5.4 Dynamic Big Banner Generator (`lib/banner.sh`)

- Pure Bash 3.2 glyph lookup (`glyph_row CHAR ROW`) using `case` statements — zero subshells/forks per character.
- Character set: `A–Z`, `0–9`, `-`, `_`, and space ` `. Input is uppercased via `tr '[:lower:]' '[:upper:]'`. Unsupported characters map to space (or `?` if desired; **Builder/Design Call:** map unsupported symbols to space and collapse leading/trailing spaces so banners stay clean).
- **3-row × 3-column Unicode block font** (`█`, `▀`, `▄`) matching the exact geometry of the existing `SELECEZZ` banner:
  - Example: `S` (`▄▀▀` / `▀▀▄` / `▀▀▀`), `E` (`█▀▀` / `█▀▀` / `▀▀▀`), `L` (`█  ` / `█  ` / `▀▀▀`), `C` (`█▀▀` / `█  ` / `▀▀▀`), `Z` (`▀▀█` / `▄▀ ` / `▀▀▀`).
  - 1-column gap between characters → visible width for `N` chars is `4N - 1`.
  - For `N = 1..12`: max width is `47` columns (`47 + 4` margins = `51` cols, strictly `<= 56` and `< 54`).
  - Centered within a 48-column virtual stage (with 2-space minimum left indent) when `N <= 10` (centered over the 40-col divider for `N <= 10`, and expanding divider smoothly up to 48 cols when `N = 11..12` while keeping total line width `<= 52`).
- **Fallback for `N > 12`:** Renders a clean centered bold single-line styled header (`✦  <NAME>  ✦`, truncated at 44 chars if longer) so long names never wrap or exceed 56 columns.
- **Two-tone split coloring:** First `ceil(N/2)` characters use the theme's secondary/left accent color (bold on rows 1–2, normal on row 3); remaining characters use the primary/right accent color — preserving the signature split-color look of `SELECEZZ`.

### 5.5 Cross-Platform Detection & System Collectors (`lib/platform.sh`)

- `detect_platform`:
  - Returns `termux` if `${TERMUX_VERSION:-}` is non-empty or `${PREFIX:-}` matches `*com.termux*` or `command -v getprop` exists on Android.
  - Returns `macos` if `uname -s` is `Darwin`.
  - Returns `linux` otherwise.
- Collectors (all fail gracefully to sensible fallbacks, never printing stderr noise):
  1. **User:** `${USERNAME}@$(get_hostname)`
     - *Design Call:* `get_hostname` uses `hostname -s 2>/dev/null || hostname 2>/dev/null || uname -n 2>/dev/null || echo terminal`. On Termux, where `hostname` returns literal `localhost`, map `localhost` to `termux` so the prompt and dashboard read `user@termux` instead of `user@localhost`.
  2. **Device:**
     - `termux`: `getprop ro.product.model` (fallback `Android`)
     - `macos`: `sysctl -n hw.model` (fallback `Mac`)
     - `linux`: `/sys/devices/virtual/dmi/id/product_name` (skipping generic OEM placeholders like `To Be Filled By O.E.M.`, `Default string`, `System Product Name`), else `/proc/device-tree/model` (stripping NUL bytes), else `uname -n` (fallback `Linux`)
  3. **OS:**
     - `termux`: `Android <ro.build.version.release> (<arch>)`
     - `macos`: `macOS <sw_vers -productVersion> (<arch>)`
     - `linux`: `PRETTY_NAME` parsed from `/etc/os-release` + `(<arch>)` (fallback `Linux (<arch>)`)
  4. **Kernel:** `uname -r 2>/dev/null | cut -d'-' -f1`
  5. **Uptime:**
     - Try `uptime -p` (strip leading `up `).
     - On `macos` (where `uptime -p` does not exist): compute elapsed seconds from `sysctl -n kern.boottime` (`sec = N`) and `date +%s`, formatted as `Xd Yh Zm` (omitting zero leading units).
     - Fallbacks: `uptime` awk extraction, then `/proc/uptime` calculation, else `unknown`.
     - Compact strings `> 34` chars (`weeks->w`, `days->d`, `hours->h`, `minutes->m`).
  6. **Memory:**
     - `termux`/`linux`: Parse `/proc/meminfo` (`MemTotal`, `MemAvailable`, fallback `MemFree + Buffers + Cached`). Emit `<used>G <total>G <pct>`.
     - `macos`: `sysctl -n hw.memsize` + `vm_stat` (page size from `pagesize` or `vm_stat` header; used = active + wired + occupied-by-compressor pages). Emit `<used>G <total>G <pct>`.
     - Rendered as `<used>/<total> [████░░░░] <pct>%` (or `n/a`).
  7. **Storage:**
     - `termux`: `df -Ph /data` (fallback `df -h /data`)
     - `linux`/`macos`: `df -Ph /` (fallback `df -h /`)
     - Output: `<used> / <total> (<pct>)` (fallback `n/a`).
  8. **Local IP:**
     - `macos`: `ipconfig getifaddr en0`, then `en1`, then default route interface via `route -n get default`, then `ifconfig` non-loopback `inet`.
     - `linux`/`termux`: `ip route get 1.1.1.1` (`src`), then `ip route` (`src`), then `ifconfig` non-loopback `inet`.
     - Fallback: `127.0.0.1`.
  9. **Packages:**
     - Detect in order appropriate to OS (`dpkg-query -f '.\n' -W` / `dpkg -l`, `pacman -Qq`, `rpm -qa`, `brew list --formula` + `brew list --cask` or `brew list`, `apk info`).
     - Output: `<count> (<manager>)` (fallback `n/a`).

### 5.6 Themes, Avatar & Dashboard Layout (`lib/render.sh`)

- **Theme Presets** (`THEME_COLOR`):
  - `cyan` *(default)*: Left/secondary = Vibrant Red (`\e[91m`), Right/primary = Bright Cyan (`\e[96m`) — preserves the signature `termux-welcome` look.
  - `red`: Left = Bright Red (`\e[91m`), Right = Warm Yellow (`\e[93m`)
  - `green`: Left = Bright Green (`\e[92m`), Right = Bright Cyan (`\e[96m`)
  - `purple`: Left = Bright Magenta (`\e[95m`), Right = Bright Cyan (`\e[96m`)
  - `yellow`: Left = Bright Yellow (`\e[93m`), Right = Vibrant Red (`\e[91m`)
  - `white`: Left = Crisp White (`\e[97m`), Right = Silver/Gray (`\e[37m`)
- **Avatar Frame:**
  - If `AVATAR_PATH` exists and `chafa` is available: run `chafa --probe=off --format symbols --symbols block --colors full --size 32x16 --animate off "$AVATAR_PATH"` (falling back without `--probe=off` if needed), wrap in centered two-tone rounded borders (`╭───╮` to `╰───╯`, max 34 cols frame + indent <= 42 cols).
  - **Built-in Unicode Pixel Avatar Fallback:** When `chafa` is unavailable or `AVATAR_PATH` is missing, render a crisp 32-column-wide built-in colored Unicode block-art mascot/terminal avatar (`▀`, `▄`, `█`) inside the same two-tone rounded frame (plus a short muted hint line if `chafa` isn't installed) so the dashboard always looks intentional and never crashes.
- **Width Guarantee:**
  - All stat values passed through `fit_val` (max 34 chars → `2` indent + `8` label + `3` separator + `34` value = `47` cols max).
  - Banner max `51` cols, divider `42` cols, avatar frame max `42` cols, color bar `26` cols → **every line guaranteed `<= 52` visible columns** (well under both the 56-col spec limit and 54-col Termux limit).
- **Prompt (`PS1`):**
  ```text
  ╭─[<username>@<host>]-[<cwd>]
  ╰─❯ 
  ```
  - Bash uses `\[...\]` guards and `\w` for cwd.
  - Zsh uses `%{...%}` guards and `%~` for cwd.

### 5.7 Installer, Shell Hooks & Auto-Update (`install.sh`)

1. **Cross-Platform `chafa` Installation:**
   - Detect package manager and install `chafa` if missing (skip if `WELCOME_SKIP_PKG_INSTALL=1` for tests):
     - Termux (`pkg`): `pkg install -y chafa`
     - Debian/Ubuntu/Kali (`apt-get`): `sudo apt-get update && sudo apt-get install -y chafa` (or without `sudo` if `id -u == 0`)
     - Arch (`pacman`): `sudo pacman -S --noconfirm chafa` (or without `sudo` if root)
     - macOS (`brew`): `brew install chafa`
   - Failure to install `chafa` prints a warning and continues (never aborts installation).
2. **Global `welcome` Command Installation:**
   - `chmod +x "${REPO_DIR}/welcome.sh"`
   - Target bin dir selection:
     - Termux (`${PREFIX:-}/bin` writable): `${PREFIX}/bin/welcome`
     - Linux/macOS: `/usr/local/bin/welcome` if `/usr/local/bin` exists and is writable; otherwise `${HOME}/.local/bin/welcome` (`mkdir -p "${HOME}/.local/bin"`).
   - Create symlink `<bin_dir>/welcome -> ${REPO_DIR}/welcome.sh`.
   - Also maintain `${HOME}/welcome.sh -> ${REPO_DIR}/welcome.sh` symlink for backwards compatibility.
3. **Automatic Multi-Shell Detection (`~/.bashrc` & `~/.zshrc`):**
   - Collect target rc files:
     - Include `${HOME}/.bashrc` if it already exists.
     - Include `${HOME}/.zshrc` if it already exists.
     - Ensure the user's active login shell (`basename "${SHELL:-bash}"`) has its rc file included and created if missing (`zsh` → `~/.zshrc`, else `~/.bashrc`).
   - Idempotently replace or append the `# >>> termux-welcome >>> ... # <<< termux-welcome <<<` block in each target rc file (zero duplicates across repeated runs):
     - Adds `export PATH="$HOME/.local/bin:$PATH"` if installed into `~/.local/bin` (guarded so it doesn't duplicate PATH entries).
     - Adds `alias update-welcome='welcome --update && source <rc_file>'`.
     - Defines a small interactive `welcome()` wrapper function that invokes `command welcome "$@"` and, when `--user`/`-u` or `--theme`/`-t` succeeds, immediately evaluates `command welcome --ps1 <bash|zsh>` so `PS1` updates live in the current shell.
     - On interactive startup (`case "$-" in *i*) ... ;; esac`):
       - Launches silent non-blocking background auto-update: `( (command welcome --bg-update || true) </dev/null >/dev/null 2>&1 & )`
       - Runs `clear && WELCOME_NO_AUTO_UPDATE=1 command welcome`
       - Loads prompt: `eval "$(command welcome --ps1 <bash|zsh>)"`
4. **Hushlogin & Preview:**
   - Touch `~/.hushlogin` if absent (silences default Termux/macOS login MOTD).
   - Run `WELCOME_NO_AUTO_UPDATE=1 "$BIN_PATH"` to preview the dashboard.

### 5.8 Documentation & Installed Skill Updates

- **`README.md`:**
  - Universal title & cross-platform badges/summary (Termux, Ubuntu/Debian, Arch, macOS; Bash & Zsh).
  - Copy-paste one-line install command (`git clone https://github.com/Selecezz/termux-welcome.git ~/termux-welcome && bash ~/termux-welcome/install.sh`).
  - CLI customization reference with concrete examples for `welcome --name`, `welcome --user`, `welcome --avatar`, `welcome --theme`, `welcome --update`, and `welcome --help`.
  - `~/.config/termux-welcome/config.env` reference table and auto-update explanation.
- **Skill (`SKILL.md`):**
  - Sync both `.agents/skills/termux-welcome/SKILL.md` and `~/.gemini/config/skills/termux-welcome/SKILL.md` with the new modular layout, config system, CLI commands, and verification checklist.

### 5.9 Verification & Delivery
- Run automated unit + sandboxed install test suite (`bash tests/run_tests.sh`).
- Test live CLI flags (`--help`, `--name`, `--user`, `--avatar`, `--theme`, `--ps1`) in the terminal (without corrupting the user's final desired config, or restoring defaults after test runs).
- Confirm max visible line width `<= 56` (and `< 54` on standard layouts) and startup latency `< 0.5s`.
- Run `install.sh` cleanly, verify idempotency, then commit all changes and push to `origin main`.

---

## 6. Left to the Builder

- Exact pixel pattern of the built-in Unicode fallback avatar (must fit cleanly inside the 32-column inner frame and use the active theme palette).
- Exact helper function names internal to `lib/*.sh` beyond the public interfaces specified above.
- Exact test helper implementation in `tests/run_tests.sh` (must cover config creation/escaping/updates, banner glyphs & width <= 56, mocked Termux/Linux/macOS platform collectors, CLI flags & error handling, and sandboxed idempotent `install.sh` for bash & zsh).
