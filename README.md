# termux-welcome

Sleek, mobile-friendly Neofetch-style Termux startup dashboard and matching shell prompt (`56–60` columns wide, zero external dependencies).

## Preview

- **Left Column**: Rounded icy light-blue frame with a minimalist white-on-black `• _ •` pixel avatar.
- **Right Column**: `SELECEZZ` header, live Android/Termux system stats (`User`, `Device`, `OS`, `Kernel`, `Uptime`, `Memory` bar, `Storage`, `Local IP`, `Packages`), and terminal color swatches.
- **Prompt (`PS1`)**: Matching two-line icy light-blue and white prompt:
  ```text
  ╭─[selecezz@termux]-[~]
  ╰─❯
  ```

## Quick Install (Termux)

```bash
git clone https://github.com/Selecezz/termux-welcome.git ~/termux-welcome && cd ~/termux-welcome && bash install.sh
```

Then reload your shell:

```bash
source ~/.bashrc
```

## Standalone Run

```bash
bash ~/welcome.sh
```

## What `install.sh` Does

1. Marks `welcome.sh` executable (`chmod +x`).
2. Links `~/welcome.sh` to the cloned script.
3. Safely appends `clear && bash ~/welcome.sh` and the custom `PS1` export to `~/.bashrc` (idempotent — safe to run twice).
4. Creates `~/.hushlogin` to silence Termux's default login banner.
