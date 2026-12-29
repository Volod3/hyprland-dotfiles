# Рядок запиту «бульбашками»: тека · гілка git · час довгої команди · код помилки.
# Кольори 58 (скло бульбашки) і 100 (текст на акценті) пише tools/theme у kitty/theme-colors.conf.
# Поза kitty (VS Code, TTY, ssh) круглих країв у шрифті може не бути — там той самий рядок без бульбашок.
function __pill --argument-names bg fg text
    printf '\e[0;38;5;%sm\ue0b6\e[48;5;%s;38;5;%sm%s\e[0;38;5;%sm\ue0b4\e[0m' $bg $bg $fg $text $bg
end

function fish_prompt
    set -l code $status
    set -l took $CMD_DURATION
    set -l dir (string replace -r "^$HOME(?=/|\$)" '~' -- $PWD)
    set -l parts (string split / -- $dir)
    # довгий шлях — лише кінець, щоб бульбашка не лізла за край
    test (string length -- $dir) -gt (math "max(24, $COLUMNS - 40)"); and set dir "…/"(string join / -- $parts[-2..-1])
    set -l br (command git symbolic-ref --short HEAD 2>/dev/null)
    set -l secs
    test -n "$took"; and test $took -gt 1000; and set secs (math --scale=1 "$took / 1000")s

    if test "$TERM" != xterm-kitty
        set_color -o blue; echo -n $dir; set_color normal; set_color brblack
        test -n "$br"; and echo -n "  $br"
        test -n "$secs"; and echo -n "  $secs"
    else
        set -q __prompt_seen; and echo            # порожній рядок між командами, але не вгорі чистого екрана
        set -g __prompt_seen 1
        set -l ic 󰉋
        test "$dir" = '~'; and set ic 󰋜
        printf '\e[0;34m\ue0b6\e[44;38;5;100;1m%s %s\e[0;34m\ue0b4\e[0m' $ic $dir
        test -n "$br"; and echo -n " "(__pill 58 7 "󰘬 $br")
        test -n "$secs"; and echo -n " "(__pill 58 7 "󰔟 $secs")
        test $code -ne 0; and echo -n " "(__pill 58 1 "󰅖 $code")
    end
    echo
    test $code -eq 0; and set_color cyan; or set_color red
    echo -n "❯ "
    set_color normal
end
