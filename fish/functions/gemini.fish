function gemini --description "Run Gemini CLI with ~/.gemini/.env and Clash proxy"
    if test -f ~/.gemini/.env
        while read -l line
            set -l trimmed (string trim -- "$line")
            if test -n "$trimmed"; and not string match -q '#*' -- "$trimmed"
                set -l pair (string split -m 1 '=' -- "$trimmed")
                if test (count $pair) -eq 2
                    set -gx $pair[1] (string trim -- "$pair[2]" | string trim -c '"' | string trim -c "'")
                end
            end
        end < ~/.gemini/.env
    end
    set -gx NODE_USE_ENV_PROXY 1
    set -gx HTTP_PROXY http://127.0.0.1:7890
    set -gx HTTPS_PROXY http://127.0.0.1:7890
    set -gx ALL_PROXY socks5://127.0.0.1:7890
    command gemini $argv
end
