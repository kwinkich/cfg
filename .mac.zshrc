# ==============================================================================
#                                 UNIFIED ZSH CONFIG
# ==============================================================================

# --- СИСТЕМНОЕ ОПРЕДЕЛЕНИЕ ---
if [[ "$OSTYPE" == "darwin"* ]]; then
    IS_MAC=true
else
    IS_MAC=false
fi

# --- ПУТИ И ОКРУЖЕНИЕ ---
export PATH="$HOME/.local/bin:/usr/local/bin:$PATH"
if $IS_MAC; then
    export EDITOR="zed --wait"
    export VISUAL="zed --wait"
    # --- БЕЗОПАСНЫЙ АВТОЗАПУСК TMUX ---
    if [[ -z "$TMUX" && -n "$PS1" ]]; then
        # Проверка, чтобы не запускаться в легких терминалах или IDE
        if [[ "$TERM_PROGRAM" != "vscode" && "$TERMINAL_EMULATOR" != "JetBrains-JediTerm" ]]; then
            tmux attach-session -t default 2>/dev/null || tmux new-session -s default
        fi
    fi
else
    export EDITOR="zeditor"
    export VISUAL="zeditor"
fi

# --- ИСТОРИЯ ---
HISTSIZE=10000
SAVEHIST=10000
HISTFILE=~/.zsh_history
setopt SHARE_HISTORY
setopt HIST_IGNORE_DUPS
setopt HIST_IGNORE_SPACE

# --- ИНИЦИАЛИЗАЦИЯ ИНСТРУМЕНТОВ ---
# Мы используем Starship и Zoxide на обеих системах
eval "$(starship init zsh)"
eval "$(zoxide init zsh)"

# --- АЛИАСЫ (Универсальные) ---
alias ..='cd ..'
alias ...='cd ../..'
alias cd='z'
alias cat='bat --paging=never'
alias grep='rg'
alias ls='eza --icons --group-directories-first'
alias ll='eza -lbF --git --icons'
alias la='eza -lbhHigmuSa --time-style=long-iso --git --icons'
alias lt='eza --tree --level=2 --icons'

# --- СИСТЕМНО-ЗАВИСИМЫЕ НАСТРОЙКИ ---
if $IS_MAC; then
    # --- MAC OS (Homebrew) ---
    alias update='brew update && brew upgrade'
    alias cin='brew install'
    alias crem='brew uninstall'
    alias clean='brew cleanup'
    alias zed='open -a "Zed"'

    # NVM & Node (Mac Specific)
    export NVM_DIR="$HOME/.nvm"
    [ -s "/opt/homebrew/opt/nvm/nvm.sh" ] && \. "/opt/homebrew/opt/nvm/nvm.sh"

    # Conda (Mac Specific)
    __conda_setup="$('/Users/kwinkich/miniconda3/bin/conda' 'shell.zsh' 'hook' 2> /dev/null)"
    if [ $? -eq 0 ]; then eval "$__conda_setup"; fi

    export PATH="/Users/kwinkich/.antigravity/antigravity/bin:$PATH"
else
    # --- ARCH LINUX (Pacman/Yay) ---
    alias update='yay -Syu'
    alias cin='sudo pacman -S'
    alias crem='sudo pacman -Rns'
    alias yain='yay -S'
    alias clean='sudo pacman -Rns $(pacman -Qdtq) && sudo paccache -r'
    alias zed='zeditor'

    # Flatpak paths for Arch
    export XDG_DATA_DIRS=$XDG_DATA_DIRS:/var/lib/flatpak/exports/share:/home/kwinkich/.local/share/flatpak/exports/share
fi

# --- ФУНКЦИИ ---

# Смена темы Alacritty (Адаптировано под Mac и Linux)
atheme() {
    local themes_dir="$HOME/.config/alacritty/themes/themes"
    local config_file="$HOME/.config/alacritty/alacritty.toml"
    local selected_theme=$(ls "$themes_dir" | fzf --preview "cat $themes_dir/{}")

    if [ -n "$selected_theme" ]; then
        if $IS_MAC; then
            sed -i "" "s|import = \[\".*\"\]|import = \[\"$themes_dir/$selected_theme\"\]|" "$config_file"
        else
            sed -i "s|import = \[\".*\"\]|import = \[\"$themes_dir/$selected_theme\"\]|" "$config_file"
        fi
        echo "🎨 Применена тема: $selected_theme"
    fi
}

# Yazi с автопереходом
function y() {
    local tmp="$(mktemp -t "yazi-cwd.XXXXXX")"
    yazi "$@" --cwd-file="$tmp"
    if cwd="$(cat -- "$tmp")" && [ -n "$cwd" ] && [ "$cwd" != "$PWD" ]; then
        builtin cd -- "$cwd"
    fi
    rm -f -- "$tmp"
}

# --- АВТОСТАРТ TMUX ---
if command -v tmux &> /dev/null && [ -z "$TMUX" ]; then
    tmux attach-session -t default || tmux new-session -s default
fi

# --- ПРИВЕТСТВИЕ ---
clear
fastfetch
echo -e "\e[1;36m╭──────────────────────────────────────────────────────────╮\e[0m"
if $IS_MAC; then
    echo -e "\e[1;36m│\e[0m  🍎 \e[1;37mMacBook Pro Cheatsheet\e[0m                            \e[1;36m│\e[0m"
else
    echo -e "\e[1;36m│\e[0m  🚀 \e[1;37mArch Linux Cheatsheet\e[0m                             \e[1;36m│\e[0m"
fi
echo -e "\e[1;36m├──────────────────────────────────────────────────────────┤\e[0m"
echo -e "\e[1;36m│\e[0m  📂 \e[1;33mz [name]\e[0m   \e[0;90m->\e[0m Быстрый переход по папкам            \e[1;36m│\e[0m"
echo -e "\e[1;36m│\e[0m  📦 \e[1;33mupdate\e[0m     \e[0;90m->\e[0m Полное обновление системы            \e[1;36m│\e[0m"
echo -e "\e[1;36m│\e[0m  📂 \e[1;33my\e[0m          \e[0;90m->\e[0m Менеджер Yazi (с авто-CD)            \e[1;36m│\e[0m"
echo -e "\e[1;36m│\e[0m  🎨 \e[1;33matheme\e[0m     \e[0;90m->\e[0m Смена темы терминала                 \e[1;36m│\e[0m"
echo -e "\e[1;36m╰──────────────────────────────────────────────────────────╯\e[0m"
