---
name: termux-welcome
description: >-
  Manage, customize, test, and install the termux-welcome stacked Termux
  startup dashboard (`welcome.sh`), 24-bit TrueColor `chafa` avatar frame
  (`avatar.jpg`), vibrant red/cyan `SELECEZZ` header, live Android/Termux
  stats, matching two-line PS1 prompt, and non-blocking GitHub auto-sync.
  Use when editing, debugging, extending, or deploying `termux-welcome`.
---

# termux-welcome Skill

Runbook for maintaining, customizing, testing, and deploying the `termux-welcome` Termux startup dashboard (`~/termux-welcome`).

## Architecture & Constraints

- **Files**:
  - `avatar.jpg`: Source anime/profile image rendered live from `~/termux-welcome/avatar.jpg` (resolved through the `~/welcome.sh` symlink so updates apply immediately).
  - `welcome.sh`: Stacked vertical dashboard (`< 54` cols max) with `chafa` TrueColor rendering, automatic fallback, live Android/Termux stat collectors, red/cyan `PS1` emitter (`--ps1`), foreground update (`--update`), and silent background `git pull --ff-only --quiet` (3-second timeout).
  - `install.sh`: Installs `chafa` (`pkg install -y chafa`), links `~/welcome.sh -> ~/termux-welcome/welcome.sh`, idempotently writes/updates the `# >>> termux-welcome >>>` block in `~/.bashrc` (including `update-welcome` alias, non-blocking startup pull, and dynamic `PS1`), and creates `~/.hushlogin`.
  - `README.md`: Termux setup, avatar replacement, and auto-update documentation.
- **Horizontal Width Budget (< 54 columns strictly)**:
  - Top avatar frame: `chafa --probe=off --format symbols --symbols block --colors full --size 36x18 --animate off` framed in red (`\e[91m`) left / cyan (`\e[96m`) right rounded borders (`╭───╮` to `╰───╯`), max **38 cols** (41 cols including 3-space centering margin). Always pass `--probe=off` to avoid a 5-second terminal query timeout.
  - Banner (`SELECEZZ`): 31 cols wide, centered (37 cols total).
  - Divider: 40 cols split red/cyan (42 cols total).
  - Stats: `2` indent + `8` label + `3` (` : `) + `fit_val` max `34` = **<= 47 cols**.
- **Palette**:
  - Vibrant red (`\e[91m` / `\e[1;91m`), bright cyan (`\e[96m` / `\e[1;96m`), crisp white (`\e[97m`), muted gray (`\e[38;5;240m`).
- **Auto-Sync**:
  - `~/.bashrc` launches `( (GIT_TERMINAL_PROMPT=0 timeout 3 git -C ~/termux-welcome pull --ff-only --quiet || true) </dev/null >/dev/null 2>&1 & )` (double-subshell suppresses job control notices) and runs `WELCOME_NO_AUTO_UPDATE=1 bash ~/welcome.sh` to avoid duplicate concurrent pulls.
  - Standalone `bash ~/welcome.sh` triggers its own 3s-timeout background pull.
  - Manual refresh: `update-welcome` (`git -C ~/termux-welcome pull && source ~/.bashrc`).
- **Prompt (`PS1`)**:
  - `bash ~/welcome.sh --ps1` prints the exact `export PS1=...` line with `\[...\]` readline guards; `~/.bashrc` loads it via `eval "$(bash ~/welcome.sh --ps1)"`.

## Verification Checklist

1. **Syntax & TrueColor Render**:
   ```bash
   bash -n ~/termux-welcome/welcome.sh ~/termux-welcome/install.sh
   WELCOME_NO_AUTO_UPDATE=1 bash ~/termux-welcome/welcome.sh
   ```
2. **Line Width Check (must be < 54 visible columns on every line)**:
   ```bash
   WELCOME_NO_AUTO_UPDATE=1 bash ~/termux-welcome/welcome.sh | sed -E $'s/\033\\[[0-9;?]*[ -/]*[@-~]//g' | awk '{ if (length($0) > max) max=length($0) } END { print "Max width:", max }'
   ```
3. **Startup Latency Check (should be < 0.5s)**:
   ```bash
   time bash ~/termux-welcome/welcome.sh >/dev/null
   ```
4. **Idempotent Install**:
   Run `bash ~/termux-welcome/install.sh` twice and confirm `# >>> termux-welcome >>>` appears only once in `~/.bashrc`, `update-welcome` alias is present, and `PS1` evaluates cleanly.
