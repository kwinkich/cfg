# Optional toolchains installed in the home directory.
typeset -U path
if [[ -d "$HOME/.foundry/bin" ]]; then
    path+=("$HOME/.foundry/bin")
fi
if [[ -d "$HOME/.volta/bin" ]]; then
    export VOLTA_HOME="$HOME/.volta"
    path=("$VOLTA_HOME/bin" "${path[@]}")
fi
