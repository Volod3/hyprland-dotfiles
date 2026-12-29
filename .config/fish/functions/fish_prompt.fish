# Мінімалістичний рядок: тека · гілка git · час довгої команди. Кольори — з палітри теми kitty.
function fish_prompt
    set -l code $status
    set -l took $CMD_DURATION
    set_color -o blue
    echo -n (string replace -r "^$HOME(?=/|\$)" '~' -- $PWD)
    set_color normal
    set -l br (command git symbolic-ref --short HEAD 2>/dev/null)
    if test -n "$br"
        set_color brblack
        echo -n "  󰘬 $br"
    end
    if test -n "$took"; and test $took -gt 1000
        set_color brblack
        echo -n "  "(math --scale=1 "$took / 1000")"s"
    end
    echo
    test $code -eq 0; and set_color cyan; or set_color red
    echo -n "❯ "
    set_color normal
end
