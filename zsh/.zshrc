export PATH="$HOME/.local/bin:$HOME/.bun/bin:$PATH"
export XDG_CONFIG_HOME="$HOME/.config"
# Graphical sessions may not inherit the systemd user environment.
if [[ -z ${SSH_AUTH_SOCK:-} && -n ${XDG_RUNTIME_DIR:-} && -S "$XDG_RUNTIME_DIR/ssh-agent.socket" ]]; then
  export SSH_AUTH_SOCK="$XDG_RUNTIME_DIR/ssh-agent.socket"
fi
[[ -x /usr/bin/ksshaskpass ]] && export SSH_ASKPASS=/usr/bin/ksshaskpass
[[ -n $SSH_ASKPASS ]] && export SUDO_ASKPASS="$SSH_ASKPASS"
command -v firefox >/dev/null && export BROWSER=firefox
command -v helix >/dev/null && export EDITOR=helix VISUAL=helix

alias cat="bat"
alias ls="eza --hyperlink --group-directories-first"
alias ll="eza --hyperlink --group-directories-first -lah"
command -v xdg-open >/dev/null 2>&1 && alias open="xdg-open"

eval "$(starship init zsh)"

HOMEBREW_NO_INSTALL_UPGRADE=1
HISTORY_IGNORE="(cd|ls|pwd|exit)*"
HISTFILE=$HOME/.zsh_history
HISTSIZE=1000000
SAVEHIST=1000000

setopt INC_APPEND_HISTORY     # Immediately append to history file.
setopt EXTENDED_HISTORY       # Record timestamp in history.
setopt HIST_EXPIRE_DUPS_FIRST # Expire duplicate entries first when trimming history.
setopt HIST_IGNORE_DUPS       # Dont record an entry that was just recorded again.
setopt HIST_IGNORE_SPACE      # Do not record an event starting with a space.
setopt HIST_IGNORE_ALL_DUPS   # Delete old recorded entry if new entry is a duplicate.
setopt SHARE_HISTORY          # Share history between all sessions.
setopt HIST_REDUCE_BLANKS     # Remove superfluous blanks from each command line being added to the history.

if [[ $(uname) == "Darwin" ]]; then
  source $(brew --prefix)/share/zsh-history-substring-search/zsh-history-substring-search.zsh
  source $(brew --prefix)/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
else
  source /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh
  source /usr/share/zsh/plugins/zsh-history-substring-search/zsh-history-substring-search.zsh
  source /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
fi

zstyle ':completion:*:*:git:*' script ~/.zsh/git-completion.bash
zstyle ':completion:*' accept-exact '*(N)'
zstyle ':completion:*' file-patterns '%p(D):globbed-files *(D-/):directories' '*:all-files'
zstyle ':completion:*' completer _complete _correct _approximate
zstyle ':completion:*:correct:*' max-errors 2
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}' 'r:|[._-]=*' 'l:|=*'
zstyle ':completion:*' menu select
fpath=(~/.zsh $fpath)
autoload -Uz compinit
compinit
zstyle ':completion:*' menu select

if [[ $(uname) == "Darwin" ]]; then
	bindkey "^[[1;3C" forward-word
	bindkey "^[[1;3D" backward-word
else
  bindkey "^[[1;5C" forward-word
  bindkey "^[[1;5D" backward-word
  backward-kill-word-break() {
    local WORDCHARS='*?_-.[]~=&;!#$%^(){}<>'
    zle backward-kill-word
  }
  zle -N backward-kill-word-break
  bindkey "^H" backward-kill-word-break
fi

bindkey '^[[A' history-substring-search-up
bindkey '^[[B' history-substring-search-down

preexec() {
  # Start timer before each command
  TIMER=$(date +%s)
}

precmd() {
  # Check duration after command finishes
  if [[ -n $TIMER ]]; then
    NOW=$(date +%s)
    DURATION=$((NOW - TIMER))
    if [[ $DURATION -ge 10 ]]; then
      echo -ne "\a"
      if [[ "$(uname)" == "Darwin" ]]; then
        osascript -e "beep"
      fi
    fi
    unset TIMER
  fi
}
