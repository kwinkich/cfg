# ==============================================================================
#                                 ZSH CONFIG
# ==============================================================================

# --- ОКРУЖЕНИЕ ---
export PATH="$HOME/.local/bin:$PATH"
export EDITOR="zeditor"
export VISUAL="zeditor"

# --- ПЛАГИНЫ (Antidote) ---
[[ -f ${ZDOTDIR:-$HOME}/.antidote/antidote.zsh ]] && source ${ZDOTDIR:-$HOME}/.antidote/antidote.zsh
antidote load

# --- ИСТОРИЯ (Бесконечный лог команд) ---
HISTSIZE=10000
SAVEHIST=10000
HISTFILE=~/.zsh_history
setopt SHARE_HISTORY          # Делиться историей между терминалами
setopt HIST_IGNORE_DUPS       # Не сохранять дубликаты
setopt HIST_IGNORE_SPACE      # Не сохранять команды, начинающиеся с пробела

# --- УМНЫЙ TAB & ДОПОЛНЕНИЯ ---
zmodload zsh/complist
autoload -Uz compinit && compinit
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Z}'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"

# --- ИНИЦИАЛИЗАЦИЯ ИНСТРУМЕНТОВ ---
eval "$(starship init zsh)"
eval "$(zoxide init zsh)"

# --- АЛИАСЫ (Твои сокращения) ---

# Навигация
alias ..='cd ..'
alias ...='cd ../..'
alias cd='z'

# Замена стандартных команд на более крутые
alias ls='eza --icons --group-directories-first'
alias ll='eza -lbF --git --icons'
alias la='eza -lbhHigmuSa --time-style=long-iso --git --icons'
alias lt='eza --tree --level=2 --icons'
alias cat='bat --paging=never'
alias grep='rg'
alias zed='zeditor'

# Пакетный менеджер (Arch Power)
alias update='yay -Syu'
alias cin='sudo pacman -S'
alias crem='sudo pacman -Rns'
alias yain='yay -S'
alias clean='sudo pacman -Rns $(pacman -Qdtq) && sudo paccache -r'

# --- ФУНКЦИИ / СКРИПТЫ ---

# Смена темы Alacritty через fzf
atheme() {
    local themes_dir="$HOME/.config/alacritty/themes/themes"
    local config_file="$HOME/.config/alacritty/alacritty.toml"
    local selected_theme=$(ls "$themes_dir" | fzf --preview "cat $themes_dir/{}")

    if [ -n "$selected_theme" ]; then
        sed -i "s|import = \[\".*\"\]|import = \[\"$themes_dir/$selected_theme\"\]|" "$config_file"
        echo "🎨 Применена тема: $selected_theme"
    fi
}

# Yazi с автопереходом в папку при выходе
function y() {
    local tmp="$(mktemp -t "yazi-cwd.XXXXXX")"
    yazi "$@" --cwd-file="$tmp"
    if cwd="$(cat -- "$tmp")" && [ -n "$cwd" ] && [ "$cwd" != "$PWD" ]; then
        builtin cd -- "$cwd"
    fi
    rm -f -- "$tmp"
}

# --- ПРИВЕТСТВИЕ И ШПАРГАЛКА ---
clear
fastfetch # Если установлен, будет показывать лого Arch при запуске
echo -e "\e[1;36m╭──────────────────────────────────────────────────────────╮\e[0m"
echo -e "\e[1;36m│\e[0m  🚀 \e[1;37mArch Linux Cheatsheet\e[0m                               \e[1;36m│\e[0m"
echo -e "\e[1;36m├──────────────────────────────────────────────────────────┤\e[0m"
echo -e "\e[1;36m│\e[0m  📂 \e[1;33mz [name]\e[0m   \e[0;90m->\e[0m Быстрый переход по папкам            \e[1;36m│\e[0m"
echo -e "\e[1;36m│\e[0m  📦 \e[1;33mupdate\e[0m     \e[0;90m->\e[0m Полное обновление системы            \e[1;36m│\e[0m"
echo -e "\e[1;36m│\e[0m  🧹 \e[1;33mclean\e[0m      \e[0;90m->\e[0m Очистка системы от мусора            \e[1;36m│\e[0m"
echo -e "\e[1;36m│\e[0m  📂 \e[1;33my\e[0m          \e[0;90m->\e[0m Менеджер Yazi (с авто-CD)            \e[1;36m│\e[0m"
echo -e "\e[1;36m│\e[0m  🎨 \e[1;33matheme\e[0m     \e[0;90m->\e[0m Смена темы терминала                 \e[1;36m│\e[0m"
echo -e "\e[1;36m│\e[0m  💻 \e[1;33mbtop\e[0m       \e[0;90m->\e[0m Монитор ресурсов                     \e[1;36m│\e[0m"
echo -e "\e[1;36m╰──────────────────────────────────────────────────────────╯\e[0m"

export XDG_DATA_DIRS=$XDG_DATA_DIRS:/var/lib/flatpak/exports/share:/home/kwinkich/.local/share/flatpak/exports/share
