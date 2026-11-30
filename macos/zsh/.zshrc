path=("$HOME/.local/bin" "${path[@]}")
for ghostty_app in /Applications/Ghostty.app "$HOME/Applications/Ghostty.app"; do
    if [[ -x "$ghostty_app/Contents/MacOS/ghostty" ]]; then
        path+=("$ghostty_app/Contents/MacOS")
        break
    fi
done
unset ghostty_app

if (( $+commands[nvim] )); then
    export EDITOR=nvim VISUAL=nvim
fi

# Optional development environments.
export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
if [[ -n ${HOMEBREW_PREFIX:-} && -r "$HOMEBREW_PREFIX/opt/nvm/nvm.sh" ]]; then
    source "$HOMEBREW_PREFIX/opt/nvm/nvm.sh"
elif [[ -r "$NVM_DIR/nvm.sh" ]]; then
    source "$NVM_DIR/nvm.sh"
fi
if [[ -x "$HOME/miniconda3/bin/conda" ]]; then
    eval "$("$HOME/miniconda3/bin/conda" shell.zsh hook)"
fi

# Shared history and vi editing.
HISTSIZE=10000
SAVEHIST=10000
HISTFILE="$HOME/.zsh_history"
setopt SHARE_HISTORY HIST_IGNORE_DUPS HIST_IGNORE_SPACE
bindkey -v
bindkey '^f' vi-forward-word

if (( $+commands[zoxide] )); then
    eval "$(zoxide init zsh)"
    alias cd='z'
fi
if (( $+commands[starship] )); then
    eval "$(starship init zsh)"
fi
if [[ -n ${GHOSTTY_RESOURCES_DIR:-} && -r "$GHOSTTY_RESOURCES_DIR/shell-integration/zsh/ghostty-integration" ]]; then
    source "$GHOSTTY_RESOURCES_DIR/shell-integration/zsh/ghostty-integration"
fi

# Shortcuts.
alias ..='cd ..'
alias ...='cd ../..'
if (( $+commands[bat] )); then
    alias cat='bat --paging=never'
fi
if (( $+commands[rg] )); then
    alias grep='rg'
fi
if (( $+commands[eza] )); then
    alias ls='eza --icons --group-directories-first'
    alias ll='eza -lbF --git --icons'
    alias la='eza -lbhHigmuSa --time-style=long-iso --git --icons'
    alias lt='eza --tree --level=2 --icons'
fi
if (( $+commands[brew] )); then
    alias update='brew update && brew upgrade'
    alias cin='brew install'
    alias crem='brew uninstall'
    alias clean='brew cleanup'
fi
alias zed='open -a "Zed"'

# Pick a Ghostty theme.
gtheme() {
    if ! (( $+commands[ghostty] && $+commands[fzf] )); then
        print -u2 'gtheme: ghostty and fzf are required'
        return 1
    fi

    local theme theme_file
    theme=$(ghostty +list-themes | fzf --height=40% --reverse) || return
    theme=${theme% \(resources\)}
    theme=${theme% \(user\)}
    theme_file="$HOME/Library/Application Support/com.mitchellh.ghostty/theme/config.theme.ghostty"
    printf 'theme = %s\n' "$theme" > "$theme_file" || return
    ghostty +validate-config || return
    print -r -- "Theme: $theme. Press Cmd+Shift+, in Ghostty to reload."
}

# Open Yazi and follow its last directory.
y() {
    if ! (( $+commands[yazi] )); then
        print -u2 'y: install yazi (brew install yazi)'
        return 1
    fi

    local tmp cwd
    tmp=$(mktemp -t yazi-cwd) || return
    {
        command yazi "$@" --cwd-file="$tmp" || return
        IFS= read -r cwd < "$tmp" || true
        if [[ -n "$cwd" && "$cwd" != "$PWD" ]]; then
            builtin cd -- "$cwd"
        fi
    } always {
        command rm -f -- "$tmp"
    }
}

hello() {
    clear
    if (( $+commands[fastfetch] )); then
        fastfetch
    fi
    print -P '%F{cyan}╭──────────────────────────────────────────────╮%f'
    print -P '%F{cyan}│%f              %B⚡ QUICK COMMANDS%b               %F{cyan}│%f'
    print -P '%F{cyan}├──────────────────────────────────────────────┤%f'
    print -P '%F{cyan}│%f  %F{green}y%f          - Open the Yazi file manager      %F{cyan}│%f'
    print -P '%F{cyan}│%f  %F{green}z <name>%f   - Jump to a directory             %F{cyan}│%f'
    print -P '%F{cyan}│%f  %F{green}gtheme%f     - Pick a Ghostty theme            %F{cyan}│%f'
    print -P '%F{cyan}│%f  %F{green}g-shaders%f  - Install a shader from GitHub    %F{cyan}│%f'
    print -P '%F{cyan}╰──────────────────────────────────────────────╯%f'
}

if [[ -n ${HOMEBREW_PREFIX:-} && -r "$HOMEBREW_PREFIX/share/zsh-autosuggestions/zsh-autosuggestions.zsh" ]]; then
    ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=8'
    source "$HOMEBREW_PREFIX/share/zsh-autosuggestions/zsh-autosuggestions.zsh"
fi
