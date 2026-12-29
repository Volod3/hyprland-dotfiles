# bash, відкритий із fish (команди: bash, b, клавіші Ctrl+Alt+B). Звичайний .bashrc, але без neofetch, з охайним рядком і поверненням у fish.
neofetch() { :; }                       # .bashrc викликає його при кожному старті (2,5 с)
[ -f ~/.bashrc ] && . ~/.bashrc
unset -f neofetch

__nb_prompt() {
    local e=$?; local c=36; [ $e -ne 0 ] && c=31
    PS1="\[\e[1;34m\]\w\[\e[0m\] \[\e[90m\]bash\[\e[0m\]\n\[\e[${c}m\]\$\[\e[0m\] "
}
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
