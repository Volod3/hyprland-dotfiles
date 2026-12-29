function b --description "bash: без аргументів — увійти, з аргументами — виконати команду; тека й змінні повертаються у fish"
    set -l state (mktemp "/tmp/fish-bash.XXXXXX"); or return
    if test (count $argv) -eq 0
        FISH_BASH_STATE=$state command bash --rcfile ~/.config/bash/nested.bash -i
    else
        # просте «x=5»: змінна має лишитись у fish
        set -l opt
        string match -qr '^\s*[A-Za-z_]\w*=' -- "$argv"; and set opt -a
        FISH_BASH_STATE=$state command bash $opt -c 'trap '\''env -0 > "$FISH_BASH_STATE"'\'' EXIT; eval "$1"' bash "$argv"
    end
    set -l code $status
    set -l dir
    for kv in (string split0 < $state)
        set -l p (string split -m1 = -- $kv)
        set -l n $p[1]
        test (count $p) -eq 2; or continue
        switch $n
            case PWD
                set dir $p[2]
            case _ SHLVL OLDPWD 'BASH*' SHELLOPTS FISH_BASH_STATE COLUMNS LINES PS1 PROMPT_COMMAND 'HIST*' TERM
            case '*'
                string match -qr '^[A-Za-z_]\w*$' -- $n; or continue
                if not set -q $n; or test "$$n" != "$p[2]"
                    if string match -qr 'PATH$' -- $n
                        set -gx $n (string split : -- $p[2])
                    else
                        set -gx $n $p[2]
                    end
                end
        end
    end
    rm -f $state
    test -n "$dir" -a "$dir" != "$PWD"; and cd $dir
    return $code
end
