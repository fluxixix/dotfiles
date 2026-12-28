function proxy --description "Enable mihomo proxy env vars (add -q for quiet)"
    set -l quiet 0
    for arg in $argv
        if contains -- $arg -q --quiet
            set quiet 1
        end
    end

    # 端口来自 ~/.config/mihomo/mihomo.env（唯一真相源），config.fish 已读进 MIHOMO_PORT
    set -l port (_mihomo_port 2>/dev/null)
    if test -z "$port"
        echo "proxy: 读不到 mihomo 端口（~/.config/mihomo/mihomo.env 不存在？）" >&2
        return 1
    end

    set -l http_proxy_url http://127.0.0.1:$port
    set -gx HTTP_PROXY $http_proxy_url
    set -gx http_proxy $http_proxy_url
    set -gx HTTPS_PROXY $http_proxy_url
    set -gx https_proxy $http_proxy_url
    set -gx ALL_PROXY socks5://127.0.0.1:$port
    set -gx all_proxy socks5://127.0.0.1:$port
    set -gx NO_PROXY "localhost,127.0.0.1,::1"
    set -gx no_proxy "localhost,127.0.0.1,::1"

    if test $quiet -eq 1
        return 0
    end
    if not lsof -nP -iTCP:$port -sTCP:LISTEN >/dev/null 2>&1
        echo "proxy: 提示：127.0.0.1:$port 当前没在监听，mihomo 可能没启动（自启项：launchctl print gui/$(id -u)/local.mihomo）" >&2
    end
    echo -e "\033[0;32m[✓] Proxy enabled\033[0m"
end
