# termux-welcome

A fast, zero-dependency startup welcome dashboard for Termux.

## Features

- **Zero external dependencies**: pure Bash + standard Termux coreutils (`awk`, `df`, `getprop`, `stty`).
- **Instant startup**: no blocking network calls.
- **Responsive layout**: automatically adapts to narrow portrait phone screens and wider landscape terminals.
- **System & resource overview**:
  - Time-aware greeting & clock
  - Android device model & OS version, kernel, shell, installed `dpkg` package count, and uptime
  - Color-coded Memory, Storage, and optional Battery progress bars
- **Themes**: `catppuccin`, `nord`, `emerald`, and `mono` (plus `--no-color`).

## Installation

```bash
git clone https://github.com/Selecezz/termux-welcome.git ~/termux-welcome
cd ~/termux-welcome
./install.sh
```

This will:
1. Symlink `bin/termux-welcome` into `$PREFIX/bin/termux-welcome`.
2. Create `~/.config/termux-welcome/config.conf` from `config.example.conf` (if not present).
3. Add an interactive-shell startup hook to `~/.bashrc` (and `~/.zshrc` if present).
4. Create `~/.hushlogin` to silence the default Termux MOTD (pass `--keep-motd` to skip).

## Usage

```text
termux-welcome [OPTIONS]

Options:
  -c, --compact        Force compact layout
  -C, --config PATH    Use a custom configuration file
      --no-color       Disable ANSI colors
  -h, --help           Show this help message
  -v, --version        Show version
```

## Configuration

Edit `~/.config/termux-welcome/config.conf`:

```bash
USER_NAME="Selecezz"
THEME="catppuccin"     # catppuccin | nord | emerald | mono
SHOW_BANNER="true"     # true | false
SHOW_TIPS="true"       # true | false
SHOW_BATTERY="auto"    # auto | true | false
COMPACT_MODE="auto"    # auto | true | false
CUSTOM_NOTE=""         # Optional status note
```

## Uninstall

```bash
cd ~/termux-welcome
./uninstall.sh         # Keeps your config
./uninstall.sh --purge # Also removes ~/.config/termux-welcome
```

## License

MIT
