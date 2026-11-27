#  Startup 
# Commands to execute on startup (before the prompt is shown)
if [[ $- == *i* ]]; then
    # This is a good place to load graphic/ascii art, display system information, etc.
    if command -v pokego >/dev/null; then
        pokego --no-title -r 1,3,6
    elif command -v pokemon-colorscripts >/dev/null; then
        pokemon-colorscripts --no-title -r 1,3,6
    elif command -v fastfetch >/dev/null; then
        # 只在支持图片的终端里显示 fastfetch（保持原 HyDE 行为）
        typeset _term="${TERM_PROGRAM:-$(ps -o comm= -p "$PPID" 2>/dev/null)}"
        case "$_term" in
            kitty|konsole|ghostty|WezTerm|wezterm) fastfetch ;;
        esac
        unset _term
    fi
fi

#  Editor 
export EDITOR=code

#  Direct plugin loading 
ZSH_AUTOSUGGEST_STRATEGY=(history)
if command -v git >/dev/null; then
    [[ -r "$HOME/.oh-my-zsh/custom/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh" ]] && \
        source "$HOME/.oh-my-zsh/custom/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh"
    [[ -r "$HOME/.oh-my-zsh/custom/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh" ]] && \
        source "$HOME/.oh-my-zsh/custom/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
fi

#  zsh 历史：保留，不自动删除 
HISTFILE=${HISTFILE:-${ZDOTDIR:-$HOME/.config/zsh}/.zsh_history}
# 上限（只有超过上限后才会裁掉最旧的记录）
HISTSIZE=100000
SAVEHIST=100000

# 每条命令执行后立即追加写入历史文件：
# - 终端崩溃 / 被强杀时也不会丢最近的历史
# - 多个终端同时开着时不会互相覆盖
setopt SHARE_HISTORY        # 包含“输入即写入”，并在各终端之间实时共享历史
setopt EXTENDED_HISTORY     # 记录时间戳（旧格式的历史行仍能正常读取）

# 明确关掉会删除历史记录的选项
unsetopt HIST_IGNORE_ALL_DUPS    # 重复命令也保留，不删旧记录
unsetopt HIST_EXPIRE_DUPS_FIRST  # 超限时不优先清理重复记录

#  Terminal QoL: zoxide / bat / atuin 
if command -v zoxide >/dev/null 2>&1; then
    eval "$(zoxide init zsh)"
fi

if command -v bat >/dev/null 2>&1; then
    export MANPAGER="sh -c 'col -bx | bat -l man -p'"
    export MANROFFOPT="-c"
fi

if command -v atuin >/dev/null 2>&1; then
    eval "$(atuin init zsh --disable-up-arrow)"
fi
