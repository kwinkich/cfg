# Ghostty + zsh dotfiles for macOS

English · [Русский](README.ru.md)

A macOS terminal setup with Ghostty, the **CRT Afterglow** theme, animated GLSL shaders, and keyboard-driven tabs and splits. The zsh profile includes Starship, zoxide, and commands for changing themes and installing shaders from GitHub.

![Ghostty preview with a starfield background and zsh command shortcuts](docs/demo.png)

## Install

1. Install [Homebrew](https://brew.sh/) and follow its `brew shellenv` instructions. Install Ghostty and the font:

   ```sh
   brew install --cask ghostty font-jetbrains-mono-nerd-font
   ```

2. Install the shell tools you want. This command enables all features:

   ```sh
   brew install git python starship zoxide zsh-autosuggestions fzf eza bat ripgrep yazi fastfetch neovim
   ```

   The base profile works with Ghostty and macOS's built-in zsh. `g-shaders` needs Git and Python 3.9+, and `gtheme` needs `fzf`. Other integrations activate when their tools are installed.

3. Clone and run the installer. No GitHub account or SSH key is required:

   ```sh
   git clone https://github.com/kwinkich/cfg.git
   cd cfg
   ./macos/install.sh
   ```

   The installer copies files into `~/Library/Application Support/com.mitchellh.ghostty/`, `~/.zshenv`, `~/.zprofile`, `~/.zshrc`, `~/.config/starship.toml`, and `~/.local/bin/g-shaders`. It backs up changed files before replacing them and prints the backup location. It does not replace entire directories.

4. Open a new Ghostty window. If Ghostty is already running, choose **Ghostty → Reload Configuration** (`Cmd+Shift+,`) first. Verify the setup in the new shell:

   ```sh
   ghostty +version
   ghostty +validate-config
   ghostty +list-fonts --family='JetBrainsMono NFP'
   g-shaders --help
   ```

   If you also have a config under `$XDG_CONFIG_HOME/ghostty/` (usually `~/.config/ghostty/`), run `ghostty +show-config` to check the effective settings.

## First-run customization

Paths below are relative to `~/Library/Application Support/com.mitchellh.ghostty/`.

| File | What it controls |
| --- | --- |
| `config.ghostty` | Starts `/bin/zsh`, sets a bar cursor, and loads the other files. |
| `theme/config.theme.ghostty` | The theme, initially **CRT Afterglow**. Run `gtheme` and reload Ghostty to change it. |
| `ui/config.ui.ghostty` | `JetBrainsMono NFP`, translucent and blurred background, padding, dimmed inactive splits, hidden macOS window buttons, and no prompt when closing a surface. |
| `notify/config.notify.ghostty` | Silent notifications for commands that run for at least 30 seconds while the terminal is unfocused; allow Ghostty notifications in macOS to get banners. |
| `shaders/config.shaders.ghostty` | Active shader chain: cursor trail → twinkling stars → retro scanlines. |
| `key-bind/config.keybind.ghostty` | All custom Ghostty shortcuts listed below. |

Comment out the `backgrounds/just-stars.glsl` entry for a calmer background. Change `custom-shader-animation = always` to `true` to animate only while focused. To disable shaders entirely, comment out all active `custom-shader` lines. Reload Ghostty after editing.

### Install shaders from GitHub

```sh
g-shaders 'https://github.com/OWNER/REPO'
g-shaders 'https://github.com/OWNER/REPO/blob/main/path/to/shader.glsl'
```

For a public repository with one `.glsl` file that defines `mainImage`, `g-shaders` installs it under `shaders/github/OWNER/REPO/` and adds an active entry to `shaders/config.shaders.ghostty`. If there are several candidates, it prints their links so you can pass the one you want. Reinstalling the same file does not duplicate its entry.

Ghostty applies active shader entries from top to bottom. New entries go at the end; to replace an effect, comment out its old entry and reload Ghostty. A valid config does not guarantee that an arbitrary GLSL shader will render.

## Keyboard shortcuts

For a sequence, press the first chord, release it, then press the second key. `[` and `]` refer to physical bracket keys.

| Shortcut | Action |
| --- | --- |
| `Ctrl+C` | Copy a selection; without one, pass the key to the terminal, typically to interrupt the command. |
| `Cmd+T` → `N` | Open a new tab. |
| `Cmd+T` → `]` | Next tab. |
| `Cmd+T` → `[` | Previous tab. |
| `Cmd+T` → `P` | Last tab in the tab bar. |
| `Cmd+T` → `T` | Rename the current tab. |
| `Cmd+S` → `R` | Split right. |
| `Cmd+S` → `D` | Split down. |
| `Cmd+S` → `L` | Split left. |
| `Cmd+S` → `U` | Split up. |
| `Cmd+S` → `A` | Split in an automatically selected direction. |
| `Cmd+S` → `]` | Next split in creation order. |
| `Cmd+S` → `[` | Previous split in creation order. |
| `Cmd+S` → `X` | Close the current surface: split, tab, or window. |
| `Cmd+Shift+,` | Reload configuration (Ghostty default). |

`Cmd+T` and `Cmd+S` are sequence prefixes. Run `ghostty +list-keybinds --plain` for all effective shortcuts, including defaults. Run `ghostty +list-keybinds --default --plain` for the factory defaults.

zsh uses vi editing: `Esc` switches to command mode, `i` returns to insert mode, and the custom `Ctrl+F` binding runs `vi-forward-word` in insert mode.

## Shell commands

| Command | Action |
| --- | --- |
| `gtheme` | Pick a Ghostty theme with `fzf`. |
| `g-shaders URL` | Install and enable a Ghostty shader from a public GitHub repository. |
| `y [directory]` | Open Yazi and change the shell's directory to the last folder visited in Yazi. |
| `hello` | Clear the screen, show Fastfetch if installed, and display a shortcut summary. |
| `cd`, `z` | Jump to paths and remembered directories with zoxide. Use `builtin cd` for native zsh behavior. |
| `..`, `...` | Move up one or two directories. |
| `cat`, `grep` | Alias to `bat --paging=never` and `rg` when present. Use `command cat` or `command grep` for the original commands. |
| `ls`, `ll`, `la`, `lt` | `eza` listings: standard, detailed with Git status, including hidden files, and a two-level tree. |
| `update`, `cin`, `crem`, `clean` | Update Homebrew and installed packages, install, uninstall, or clean up. |
| `zed` | Open Zed if installed. |

History is shared between shells in `~/.zsh_history`; commands beginning with a space are ignored. Neovim becomes `EDITOR` and `VISUAL` when installed. Starship has a small Node.js detection override. Foundry, Volta, nvm, and Miniconda are picked up when installed in the locations described in [`macos/zsh/`](macos/zsh/).

## Update and restore

Run `git pull` and `./macos/install.sh` from the clone to update. Reinstallation copies the tracked config again and may reset a locally selected theme or shader list. Locally downloaded shader files under `shaders/github/` are preserved. Recover local settings by merging them from the printed backup path, or restore an individual file:

```sh
backup="$HOME/.local/state/cfg-backups/macos.XXXXXXXX" # use the printed path
cp -pP "$backup/.zshrc" "$HOME/.zshrc"                 # if .zshrc was backed up
```

Open a new shell or reload Ghostty after restoring settings.

## Project layout and contributions

- [`macos/ghostty/`](macos/ghostty/) — Ghostty config and GLSL shaders. See [shader sources and license notices](macos/ghostty/shaders/THIRD_PARTY_NOTICES.md); licenses vary by shader.
- [`macos/zsh/`](macos/zsh/) — zsh and Starship config.
- [`macos/bin/g-shaders`](macos/bin/g-shaders) — shader installer.
- The zsh files in the repository root are legacy configs; `macos/install.sh` uses only the files under `macos/`.

Bug reports and pull requests are welcome. For setup issues, include your macOS version, `ghostty +version`, and the step that failed in a [GitHub issue](https://github.com/kwinkich/cfg/issues).
