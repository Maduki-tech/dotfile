# Interactive shells only
[[ $- != *i* ]] && return

export EDITOR="nvim"
export VISUAL="nvim"
export PATH="$HOME/.local/bin:$HOME/.cargo/bin:$PATH"

# History
HISTCONTROL=ignoreboth
HISTSIZE=10000
HISTFILESIZE=20000
shopt -s histappend checkwinsize

# Prompt
PS1='\[\e[1;34m\]\w\[\e[0m\] \$ '

# Bash completion
[[ -r /usr/share/bash-completion/bash_completion ]] && source /usr/share/bash-completion/bash_completion

# mise runtime and agent manager
command -v mise >/dev/null && eval "$(mise activate bash)"

# herdr completion
command -v herdr >/dev/null && eval "$(herdr completion bash)"

# Aliases
alias ls='ls --color=auto'
alias grep='grep --color=auto'
alias vi='nvim'
alias cc='claude --dangerously-skip-permissions'
