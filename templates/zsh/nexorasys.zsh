# NexoraSys: se carga al final de ~/.zshrc, sin reemplazarlo.
# Cada parte comprueba que su programa exista: nada falla si falta algo.

typeset -U path PATH
[[ -d "$HOME/.local/bin" ]] && path=("$HOME/.local/bin" $path)
for _nx_dir in /snap/bin /usr/local/games /usr/games /usr/local/sbin /usr/sbin /sbin; do
  [[ -d $_nx_dir ]] && path+=($_nx_dir)
done
unset _nx_dir

# --- Autocompletado (Kali ya carga compinit; solo si falta) ---
if (( ! $+functions[compdef] )); then
  autoload -Uz compinit && compinit
fi
zstyle ':completion:*' matcher-list '' 'm:{a-z}={A-Z}' 'm:{a-zA-Z}={A-Za-z}' 'r:|[._-]=* r:|=* l:|=*'
zstyle ':completion:*' menu select=long

# --- Historial (Kali ya lo configura; Debian no) ---
if [[ -z "$HISTFILE" ]]; then
  HISTFILE=~/.zsh_history HISTSIZE=2000 SAVEHIST=2000
  setopt hist_ignore_dups hist_ignore_space share_history
  bindkey -e
fi

# --- Alias ---
if (( ! $+commands[neofetch] && $+commands[fastfetch] )); then alias neofetch=fastfetch; fi
if (( $+commands[lsd] )); then
  alias ll='lsd -lh --group-dirs=first'
  alias la='lsd -a --group-dirs=first'
  alias l='lsd --group-dirs=first'
  alias lla='lsd -lha --group-dirs=first'
  alias ls='lsd --group-dirs=first'
fi
if (( $+commands[batcat] )); then
  alias cat='batcat --paging=never'
  alias catn='command cat'
  alias catnl='batcat'
fi

[[ -f ~/.fzf.zsh ]] && source ~/.fzf.zsh

# --- Funciones ---
# unalias evita un error de sintaxis si ya existía un alias con el mismo nombre
unalias mkt extractPorts settarget man fzf-lovely rmk 2>/dev/null

function mkt() { mkdir -p nmap content exploits scripts }

# Extrae IP y puertos de un informe de nmap en formato grepable
function extractPorts() {
  [[ -r "$1" ]] || { echo "Uso: extractPorts ARCHIVO"; return 1 }
  local ports ip
  ports="$(grep -oP '\d{1,5}(?=/open)' -- "$1" | sort -nu | paste -sd, -)"
  ip="$(grep -oP '\d{1,3}(\.\d{1,3}){3}' -- "$1" | sort -u | head -n 1)"
  print "\n[*] Extracting information...\n"
  print "\t[*] IP Address: $ip"
  print "\t[*] Open ports: $ports\n"
  if (( $+commands[xclip] )) && [[ -n "$DISPLAY" ]]; then
    print -rn -- "$ports" | xclip -sel clip
    print "[*] Ports copied to clipboard\n"
  fi
}

function settarget() {
  if (( $# > 2 )); then
    echo "settarget [IP] [NAME] | settarget [IP]"; return 1
  fi
  mkdir -p ~/.config/bin && print -r -- "$*" > ~/.config/bin/target
}

function man() {
  env \
    LESS_TERMCAP_mb=$'\e[01;31m' \
    LESS_TERMCAP_md=$'\e[01;31m' \
    LESS_TERMCAP_me=$'\e[0m' \
    LESS_TERMCAP_se=$'\e[0m' \
    LESS_TERMCAP_so=$'\e[01;44;33m' \
    LESS_TERMCAP_ue=$'\e[0m' \
    LESS_TERMCAP_us=$'\e[01;32m' \
    man "$@"
}

function fzf-lovely() {
  local preview='file --mime {} | grep -q binary && echo "{} is a binary file" || batcat --style=numbers --color=always --line-range=:500 {} 2>/dev/null || head -n 500 {}'
  if [[ "$1" == h ]]; then
    fzf -m --reverse --preview-window down:20 --preview "$preview"
  else
    fzf -m --preview "$preview"
  fi
}

# Borrado seguro. No tiene vuelta atrás.
function rmk() {
  [[ -f "$1" ]] || { echo "Uso: rmk ARCHIVO"; return 1 }
  scrub -p dod -- "$1"
  shred -zun 10 -v -- "$1"
}

# --- Teclas ---
bindkey "^[[H" beginning-of-line
bindkey "^[[F" end-of-line
bindkey "^[[3~" delete-char
bindkey "^[[1;3C" forward-word
bindkey "^[[1;3D" backward-word

# Esc Esc pone o quita «sudo» (sustituye al plugin que se descargaba como root)
function _nx_sudo() {
  [[ -z $BUFFER ]] && zle up-history
  if [[ $BUFFER == sudo\ * ]]; then
    BUFFER="${BUFFER#sudo }"
  else
    BUFFER="sudo $BUFFER"
  fi
  CURSOR=$#BUFFER
}
zle -N _nx_sudo
bindkey '\e\e' _nx_sudo

# --- Prompt ---
if [[ -r ~/.powerlevel10k/powerlevel10k.zsh-theme ]]; then
  NEWLINE_BEFORE_PROMPT=no      # opción de Kali; p10k gestiona sus propias líneas
  # Un apagado brusco puede dejar vacío el programa que lee el estado de Git.
  # Powerlevel10k no lo detecta y falla siempre; al borrarlo, lo descarga otra vez.
  _nx_empty=(${XDG_CACHE_HOME:-$HOME/.cache}/gitstatus/gitstatusd-*(N.L0))
  (( $#_nx_empty )) && command rm -f -- $_nx_empty
  unset _nx_empty
  source ~/.powerlevel10k/powerlevel10k.zsh-theme
  [[ -f ~/.p10k.zsh ]] && source ~/.p10k.zsh
  typeset -g POWERLEVEL9K_INSTANT_PROMPT=quiet
fi

# --- Plugins (Kali suele cargarlos ya; cargarlos dos veces da problemas) ---
if (( ! $+functions[_zsh_autosuggest_start] )) &&
   [[ -r /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh ]]; then
  source /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh
fi
if (( ! $+functions[_zsh_highlight] )) &&
   [[ -r /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ]]; then
  source /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
fi
