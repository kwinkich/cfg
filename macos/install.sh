#!/bin/zsh
set -eu

if [[ $# -ne 0 ]]; then
    print -u2 "Использование: $0"
    exit 2
fi

bundle=${0:A:h}
ghostty_dir='Library/Application Support/com.mitchellh.ghostty'
backup_root="$HOME/.local/state/cfg-backups"
backup=''

install_file() {
    local source=$1 relative=$2 mode=${3:-644}
    local target="$HOME/$relative"

    if [[ -d "$target" ]]; then
        print -u2 -r -- "Ожидался файл, но найден каталог: $target"
        return 1
    fi
    if [[ ! -L "$target" && -f "$target" ]] && cmp -s "$source" "$target"; then
        if [[ "$mode" != 755 || -x "$target" ]]; then
            return 0
        fi
    fi

    if [[ -e "$target" || -L "$target" ]]; then
        if [[ -z "$backup" ]]; then
            mkdir -p -- "$backup_root"
            backup=$(mktemp -d "$backup_root/macos.XXXXXXXX")
            print -r -- "Резервная копия: $backup"
        fi
        local saved="$backup/$relative"
        mkdir -p -- "${saved:h}"
        cp -pP -- "$target" "$saved"
    fi

    mkdir -p -- "${target:h}"
    /usr/bin/install -S -m "$mode" -- "$source" "$target"
    print -r -- "Установлено: $relative"
}

for source in "$bundle"/ghostty/**/*(.); do
    relative=${source#"$bundle/ghostty/"}
    install_file "$source" "$ghostty_dir/$relative"
done
for name in .zshenv .zprofile .zshrc; do
    install_file "$bundle/zsh/$name" "$name"
done
install_file "$bundle/zsh/starship.toml" '.config/starship.toml'
install_file "$bundle/bin/g-shaders" '.local/bin/g-shaders' 755

print 'Готово. Открой новое окно zsh и перезагрузи конфигурацию Ghostty.'
