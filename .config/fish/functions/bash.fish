function bash --wraps=bash --description "без аргументів — зручний вхід у bash (див. b), інакше звичайний bash"
    if test (count $argv) -eq 0; and status is-interactive; and isatty stdin
        b
    else
        command bash $argv
    end
end
