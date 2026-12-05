# termux-welcome

Mobile-friendly stacked Termux startup dashboard with a 24-bit TrueColor `chafa` avatar header, red & cyan `SELECEZZ` branding, live Android/Termux stats (`< 54` columns wide), matching two-line `PS1`, and silent non-blocking GitHub auto-updates.

## Features

- **Top Avatar Frame**: Renders `~/termux-welcome/avatar.jpg` in 24-bit TrueColor block symbols (`chafa --probe=off --format symbols --symbols block --colors full --size 36x18`) centered inside a rounded red/cyan frame (`╭───╮` to `╰───╯`). Automatically installs `chafa` or falls back cleanly if unavailable.
- **Stacked Mobile Layout (`< 54` cols)**:
  - Vibrant red & cyan block-letter `SELECEZZ` header + split red/cyan divider.
  - Live system info: `User`, `Device`, `OS`, `Kernel`, `Uptime`, `Memory` (with colored `[████░░░░]` bar), `Storage`, `Local IP`, and `Packages`.
  - Compact terminal color swatches (`███`) at the bottom.
- **Matching Two-Line `PS1` Prompt** (red & cyan):
  ```text
  ╭─[selecezz@termux]-[~]
  ╰─❯
  ```
- **Automatic GitHub Syncing**:
  - On every Termux launch, a silent background `git -C ~/termux-welcome pull --ff-only --quiet` runs with a 3-second timeout so offline launches are never delayed.
  - `welcome.sh` always reads `~/termux-welcome/avatar.jpg` directly via symlink resolution, so pushing a new `avatar.jpg` or script update applies automatically.
  - Run `update-welcome` anytime for an immediate foreground pull and shell reload.

## Quick Install (Termux)

```bash
git clone https://github.com/Selecezz/termux-welcome.git ~/termux-welcome && cd ~/termux-welcome && bash install.sh
```

Then reload your shell:

```bash
source ~/.bashrc
```

## Updating Your Avatar

Replace `~/termux-welcome/avatar.jpg` (or commit & push a new `avatar.jpg` to `Selecezz/termux-welcome`), then either restart Termux or run:

```bash
update-welcome
```

## Standalone Commands

```bash
bash ~/welcome.sh           # Render dashboard (and trigger background sync)
bash ~/welcome.sh --update  # Foreground git pull --ff-only
bash ~/welcome.sh --ps1     # Print export PS1='...' snippet
update-welcome              # Pull latest commits + reload ~/.bashrc
```

## What `install.sh` Does

1. Installs `chafa` via `pkg install -y chafa` if not already installed.
2. Marks `welcome.sh` executable (`chmod +x`) and symlinks `~/welcome.sh -> ~/termux-welcome/welcome.sh`.
3. Idempotently adds/updates the `# >>> termux-welcome >>>` block in `~/.bashrc` with:
   - `alias update-welcome='git -C ~/termux-welcome pull && source ~/.bashrc'`
   - Non-blocking background `git pull --ff-only --quiet` (3s timeout) on interactive launch
   - `clear && bash ~/welcome.sh` and dynamic `PS1` loading (`eval "$(bash ~/welcome.sh --ps1)"`)
4. Creates `~/.hushlogin` to silence Termux's default login banner.
