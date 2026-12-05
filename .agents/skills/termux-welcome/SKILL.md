---
name: termux-welcome
description: >-
  Manage, customize, test, and install the termux-welcome Neofetch-style
  Termux startup dashboard (`welcome.sh`), minimalist `• _ •` pixel avatar,
  live Android/Termux stat collectors, and matching two-line PS1 prompt.
  Use when editing, debugging, extending, or deploying `termux-welcome`.
---

# termux-welcome Skill

Runbook for maintaining and installing the `termux-welcome` Termux startup dashboard (`~/termux-welcome`).

## Architecture & Constraints

- **Files**:
  - `welcome.sh`: Standalone pure-Bash dashboard (no `figlet`, `lolcat`, or `neofetch`).
  - `install.sh`: Marks `welcome.sh` executable, links `~/welcome.sh`, and idempotently appends the interactive startup hook and `PS1` export to `~/.bashrc`.
  - `README.md`: Termux setup and usage documentation.
- **Horizontal Width Budget (56–60 columns max)**:
  - Left column (`AVATAR`): exactly **15 columns** (`╭─────────────╮` to `╰─────────────╯`), 10 rows tall, black background (`\e[40m`) reset before the right border.
  - Column gap: **2 spaces**.
  - Right column (`RIGHT`): **<= 41 columns** (`fit_val` caps stat values at 30 chars; label prefix is 10 chars) so total rendered width stays within **56–58 columns** and never wraps in Termux portrait mode.
- **Palette**:
  - Icy light-blue (`\e[38;5;117m`), cyan (`\e[96m`), crisp white (`\e[97m`), muted divider (`\e[38;5;240m`).
- **Prompt (`PS1`)**:
  - `bash welcome.sh --ps1` prints the exact `export PS1=...` line with `\[...\]` readline guards.

## Verification Checklist

1. **Syntax & Render**:
   ```bash
   bash -n ~/termux-welcome/welcome.sh ~/termux-welcome/install.sh
   bash ~/termux-welcome/welcome.sh
   ```
2. **Line Width Check (must be <= 60 visible columns on every line)**:
   ```bash
   bash ~/termux-welcome/welcome.sh | sed -E $'s/\033\\[[0-9;]*[a-zA-Z]//g' | awk '{ if (length($0) > max) max=length($0) } END { print "Max width:", max }'
   ```
3. **Idempotent Install**:
   Run `bash ~/termux-welcome/install.sh` twice and confirm `# >>> termux-welcome >>>` appears only once in `~/.bashrc`.
