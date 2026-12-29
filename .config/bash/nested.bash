# bash, відкритий із fish (команди: bash, b, клавіші Ctrl+Alt+B). Звичайний .bashrc, але без neofetch, з охайним рядком і поверненням у fish.
neofetch() { :; }                       # .bashrc викликає його при кожному старті (2,5 с)
[ -f ~/.bashrc ] && . ~/.bashrc
unset -f neofetch

__nb_prompt() {
    local e=$?; local c=36; [ $e -ne 0 ] && c=31
    if [ "$TERM" = xterm-kitty ]; then      # ті самі бульбашки, що й у fish
        local L=$'\ue0b6' R=$'\ue0b4' ic=$'\U000f024b'; [ "$PWD" = "$HOME" ] && ic=$'\U000f02dc'
        PS1="\n\[\e[0;34m\]$L\[\e[44;38;5;100;1m\]$ic \w\[\e[0;34m\]$R\[\e[0m\] \[\e[0;38;5;58m\]$L\[\e[48;5;58;37m\]bash\[\e[0;38;5;58m\]$R\[\e[0m\]"
        [ $e -ne 0 ] && PS1+=" \[\e[0;38;5;58m\]$L\[\e[48;5;58;31m\]"$'\U000f0156'" $e\[\e[0;38;5;58m\]$R\[\e[0m\]"
        PS1+="\n\[\e[${c}m\]\$\[\e[0m\] "
    else
        PS1="\[\e[1;34m\]\w\[\e[0m\] \[\e[90m\]bash\[\e[0m\]\n\[\e[${c}m\]\$\[\e[0m\] "
    fi
}
PROMPT_DIRTRIM=4
PROMPT_COMMAND=__nb_prompt
shopt -s histappend checkwinsize autocd 2>/dev/null
HISTCONTROL=ignoreboth
bind 'set show-all-if-ambiguous on'
bind 'set completion-ignore-case on'
bind '"\e[A": history-search-backward'
bind '"\e[B": history-search-forward'
bind '"\e\C-b": "\C-a\C-k exit\C-m"'    # Ctrl+Alt+B — назад у fish
[ -n "$FISH_BASH_STATE" ] && trap 'env -0 > "$FISH_BASH_STATE"' EXIT      # fish підхопить теку й змінні
printf '\e[90mbash · Ctrl+D, exit або Ctrl+Alt+B — назад у fish\e[0m\n'
