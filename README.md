# termux-welcome (`welcome`)

Universal, cross-platform terminal welcome dashboard & CLI for **Termux (Android)**, **Linux (Ubuntu / Debian / Kali / Arch)**, and **macOS**, supporting both **Bash** and **Zsh**.

Renders a 24-bit TrueColor `chafa` avatar (with a crisp built-in Unicode pixel avatar fallback), dynamic Unicode block-letter banner for any custom display name, live cross-platform system telemetry (`<= 56` cols mobile-safe), matching two-line `PS1` prompt, persistent per-user config, and silent non-blocking GitHub auto-updates.

## Quick One-Line Install

Works on **Termux**, **Ubuntu / Debian / Kali**, **Arch Linux**, and **macOS**:

```bash
git clone https://github.com/Selecezz/termux-welcome.git ~/termux-welcome && bash ~/termux-welcome/install.sh
```

Then reload your shell (or open a new terminal):

```bash
source ~/.bashrc   # Bash
source ~/.zshrc    # Zsh
```

## Customize Anytime (`welcome` CLI)

All settings are saved in `~/.config/termux-welcome/config.env`, so `git pull` / `welcome --update` never overwrites your customizations.

```bash
# Change the big block-letter display name (previews immediately)
welcome --name "CYBER"
welcome -n "NEO-01"

# Change the displayed username and PS1 prompt
welcome --user "alex"
welcome -u "selecezz"

# Set any custom avatar image (.jpg, .jpeg, .png, .webp, .gif)
welcome --avatar ~/Pictures/avatar.png
welcome -a /sdcard/Download/profile.jpg

# Switch accent color theme (cyan, red, green, purple, yellow, white)
welcome --theme purple
welcome -t green

# Pull the latest updates from GitHub & refresh
welcome --update

# Show all commands and examples
welcome --help
```

## Supported Platforms & Shells

| Platform | `chafa` Auto-Install | System Telemetry | `welcome` Install Path |
|---|---|---|---|
| **Termux (Android)** | `pkg install -y chafa` | `getprop`, `/proc`, `/data`, `dpkg` | `$PREFIX/bin/welcome` |
| **Debian / Ubuntu / Kali** | `sudo apt-get install -y chafa` | `/etc/os-release`, DMI, `/proc`, `dpkg` | `/usr/local/bin` or `~/.local/bin` |
| **Arch Linux** | `sudo pacman -S --noconfirm chafa` | `/etc/os-release`, DMI, `/proc`, `pacman` | `/usr/local/bin` or `~/.local/bin` |
| **macOS** | `brew install chafa` | `sw_vers`, `sysctl`, `vm_stat`, `ipconfig`, `brew` | `/usr/local/bin` or `~/.local/bin` |

- **Shells:** Automatically detects and configures `~/.bashrc` and/or `~/.zshrc` with native prompt escaping (`\[...\]` for Bash, `%{...%}` for Zsh) and zero duplicate blocks on re-install.
- **No `chafa`? No problem:** Falls back cleanly to a built-in colored Unicode pixel mascot inside the same rounded frame.

## Configuration (`~/.config/termux-welcome/config.env`)

Created automatically on first run:

```bash
DISPLAY_NAME="SELECEZZ"
USERNAME="$(whoami)"
AVATAR_PATH="$HOME/termux-welcome/avatar.jpg"
THEME_COLOR="cyan"
AUTO_UPDATE="true"
```

- Set `AUTO_UPDATE="false"` to disable silent background `git pull` on terminal startup.
- Custom avatars passed to `welcome --avatar` are copied into `~/.config/termux-welcome/custom_avatar.<ext>`.

## Features

- **Dynamic Pure-Bash Block Font:** Renders any custom `DISPLAY_NAME` (`A–Z`, `0–9`, `-`, `_`) in crisp 3×3 Unicode block letters (`█`, `▀`, `▄`) with zero external font dependencies (`figlet` not required), automatically falling back to a centered styled header for names over 12 characters so output stays `<= 56` columns wide.
- **Live System Info:** `User`, `Device`, `OS`, `Kernel`, `Uptime`, `Memory` (with `[████░░░░]` progress bar), `Storage`, `Local IP`, and `Packages`.
- **Matching Two-Line Prompt (`PS1`):**
  ```text
  ╭─[user@host]-[~]
  ╰─❯
  ```
  Running `welcome --user` or `welcome --theme` refreshes your live prompt immediately in interactive shells.
- **Non-Blocking Auto-Sync:** Background `git pull --ff-only --quiet` with a 3-second timeout keeps offline startup fast (`< 1s` even on mobile ARM).

## Running Tests

```bash
bash tests/run_tests.sh
```

## License

[MIT License](LICENSE) © 2026 Selecezz
