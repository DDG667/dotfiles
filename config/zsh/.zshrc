# ~/.config/zsh/.zshrc
# Standalone Zsh configuration

# Prefer user-local binaries
export PATH="$HOME/.local/bin:$PATH"

# Completion system
fpath+=~/.zfunc
autoload -Uz compinit
compinit
zstyle ':completion:*' menu select

# Custom functions and completions
for file in "${ZDOTDIR:-$HOME/.config/zsh}"/functions/*.zsh; do
    [[ -r "$file" ]] && source "$file"
done
for file in "${ZDOTDIR:-$HOME/.config/zsh}"/completions/*.zsh; do
    [[ -r "$file" ]] && source "$file"
done

# Prompt
if command -v starship >/dev/null 2>&1; then
    export STARSHIP_CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/starship"
    export STARSHIP_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/starship/starship.toml"
    eval "$(starship init zsh)"
fi

# User settings: history, plugins, startup information
[[ -r "${ZDOTDIR:-$HOME/.config/zsh}/user.zsh" ]] && source "${ZDOTDIR:-$HOME/.config/zsh}/user.zsh"

# conda
if [ -f /opt/miniforge/etc/profile.d/conda.sh ]; then
    . "/opt/miniforge/etc/profile.d/conda.sh"
fi
