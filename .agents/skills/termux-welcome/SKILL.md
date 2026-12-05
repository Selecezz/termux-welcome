---
name: termux-welcome
description: >-
  Manage, customize, test, and install the universal cross-platform `welcome`
  terminal dashboard (`Selecezz/termux-welcome`) for Termux (Android), Linux
  (Ubuntu/Debian/Arch), and macOS across Bash and Zsh, including persistent
  config (`~/.config/termux-welcome/config.env`), CLI flags (`--name`, `--user`,
  `--avatar`, `--theme`, `--update`, `--help`), pure-Bash dynamic block banner,
  TrueColor `chafa` + Unicode pixel avatar fallback, and non-blocking GitHub
  auto-sync. Use when editing, debugging, extending, or deploying `termux-welcome`.
---

# termux-welcome (`welcome`) Skill

Runbook for maintaining, customizing, testing, and deploying the universal cross-platform `welcome` dashboard (`~/termux-welcome`).

## Architecture & Constraints

- **Modular Pure Bash 3.2+ Layout** (must stay macOS Bash 3.2 compatible — no `declare -A`, no `${var^^}`, no GNU-only `readlink -f`):
  - `welcome.sh`: Executable CLI entrypoint (symlinked as `$PREFIX/bin/welcome`, `/usr/local/bin/welcome`, or `~/.local/bin/welcome`, plus `~/welcome.sh`). Resolves `REPO_DIR` via POSIX symlink loop.
  - `lib/config.sh`: Manages `~/.config/termux-welcome/config.env` (`DISPLAY_NAME`, `USERNAME`, `AVATAR_PATH`, `THEME_COLOR`, `AUTO_UPDATE`) with auto-creation, safe escaping (`\`, `"`, `$`, `` ` ``), atomic updates via `awk` `ENVIRON[...]`, and `WELCOME_CONFIG_DIR` test override.
  - `lib/banner.sh`: Pure Bash `case`-based 3×3 Unicode block-letter generator (`A–Z`, `0–9`, `-`, `_`, space) with two-tone split coloring and centered `✦ NAME ✦` fallback for `> 12` chars.
  - `lib/platform.sh`: Cross-platform OS detector (`termux`, `macos`, `linux`) and 9 stat collectors (`User`, `Device`, `OS`, `Kernel`, `Uptime`, `Memory`, `Storage`, `Local IP`, `Packages`) with safe fallbacks when optional tools are missing.
  - `lib/render.sh`: 6 theme presets (`cyan`, `red`, `green`, `purple`, `yellow`, `white`), 32×16 `chafa --probe=off` framed renderer + built-in 32-col Unicode pixel avatar fallback, stacked layout, and Bash (`\[...\]`) / Zsh (`%{...%}` with real ESC bytes) `PS1` emitters.
  - `install.sh`: Cross-platform `chafa` installer (`pkg`/`apt-get`/`pacman`/`brew`), global `welcome` symlink installer, automatic `~/.bashrc` & `~/.zshrc` idempotent hook manager (`# >>> termux-welcome >>>`), live-PS1 `welcome()` wrapper function, and `~/.hushlogin`.
  - `tests/run_tests.sh`: Automated unit, width, CLI, and sandboxed installer test suite.
- **Horizontal Width Budget (`<= 56` cols strictly; `<= 53` cols on standard layouts)**:
  - Avatar frame: `chafa --probe=off --format symbols --symbols block --colors full --size 32x16 --animate off` (or 32-col pixel fallback), framed <= 42 cols.
  - Banner: 3×3 block letters (1–12 chars, max 49 cols) or centered fallback header (max 52 cols).
  - Stats: `2` indent + `8` label + `3` (` : `) + `fit_val` max `34` = **<= 47 cols**.
- **CLI Commands**:
  - `welcome`, `welcome --name|-n`, `welcome --user|-u`, `welcome --avatar|-a`, `welcome --theme|-t`, `welcome --update`, `welcome --ps1 [bash|zsh]`, `welcome --bg-update`, `welcome --help|-h`.
- **Auto-Sync**:
  - Respects `AUTO_UPDATE="true"` in `config.env`. Non-blocking 3s-timeout `git pull --ff-only --quiet` via `welcome --bg-update` never clobbers `~/.config/termux-welcome/`.

## Verification Checklist

1. **Syntax & Automated Test Suite**:
   ```bash
   bash -n ~/termux-welcome/welcome.sh ~/termux-welcome/install.sh ~/termux-welcome/lib/*.sh ~/termux-welcome/tests/run_tests.sh
   bash ~/termux-welcome/tests/run_tests.sh
   ```
2. **Visible Line Width Check (must be `<= 56`, `< 54` on default layout)**:
   ```bash
   WELCOME_NO_AUTO_UPDATE=1 welcome | sed -E $'s/\033\\[[0-9;?]*[ -/]*[@-~]//g' | while IFS= read -r l; do echo "${#l}"; done | sort -n | tail -n 1
   ```
3. **Startup Latency Check (should be `< 1s` on mobile ARM)**:
   ```bash
   time WELCOME_NO_AUTO_UPDATE=1 welcome >/dev/null
   ```
4. **Live CLI & Idempotent Install Check**:
   - Run `bash ~/termux-welcome/install.sh` twice and verify `# >>> termux-welcome >>>` appears once per rc file and `command -v welcome` resolves cleanly.
   - Verify `welcome --help`, `welcome --name`, `welcome --user`, `welcome --avatar`, and `welcome --theme` work end to end.
