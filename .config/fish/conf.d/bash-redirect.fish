# Команда, яку fish не розуміє, а bash розуміє, сама виконується через bash:
#   for i in 1 2; do echo $i; done   →   b 'for i in 1 2; do echo $i; done'
# Рядок замінюється на видиме «b …», тож завжди видно, що запущено; в історії він теж такий.
# Вимкнути:  set -U bash_redirect off
status is-interactive; or exit

function __br_needs_bash --argument-names cmd
    commandline --is-valid
    set -l valid $status
    if test $valid -eq 0
        # синтаксично годиться й у fish, але це слова bash
        string match -qr '^\s*(\[\[|declare|typeset|shopt|let|readonly)\s' -- $cmd; and return 0
        string match -qr '^\s*[A-Za-z_]\w*=("[^"]*"|\'[^\']*\'|\S*)\s*$|(^|\s)<\(' -- $cmd; and return 0      # x=5  ·  diff <(a) <(b)
        set -l m (string match -r '^\s*(?:source|\.)\s+(\S+)\s*$' -- $cmd); or return 1
        set -l f (string replace -r '^~(?=/)' $HOME -- $m[2])
        test -f "$f"; and string match -qr '(\.sh|\.bash|/activate|^activate)$' -- $f; or return 1
        return 0
    end
    # незавершений рядок fish (if / while / begin …) не чіпаємо — лише явні слова bash
    if test $valid -eq 2
        string match -qr '(^|[;\s])(do|then|done|fi|esac)([;\s]|$)|<<|\(\)\s*\{' -- $cmd; or return 1
    end
    command bash -n -c "$cmd" 2>/dev/null
end

function __br_enter
    if test "$bash_redirect" = off; or commandline --paging-mode; or commandline --search-mode
        commandline -f execute
        return
    end
    set -l cmd (commandline -b | string collect)
    if test -n "$cmd"; and __br_needs_bash "$cmd"
        set -l m (string match -r '^\s*(?:source|\.)\s+(\S+/activate|activate)\s*$' -- $cmd)
        if test (count $m) -eq 2; and test -f (string replace -r '^~(?=/)' $HOME -- $m[2]).fish
            commandline -r -- "source $m[2].fish"       # venv має власний файл для fish
        else
            commandline -r -- "b "(string escape -- $cmd)
        end
    end
    commandline -f execute
end
bind enter __br_enter
bind ctrl-alt-b 'commandline -r b; commandline -f execute'
