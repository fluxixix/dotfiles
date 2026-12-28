function mh --description "Start mihomo with the dotfiles config (foreground)"
    set -l dir $HOME/.config/mihomo
    if not test -f $dir/config.yaml
        echo "mh: 找不到 $dir/config.yaml（先跑 scripts/restore.sh 软链配置）" >&2
        return 1
    end
    set -l port (_mihomo_port 2>/dev/null)
    if test -z "$port"
        echo "mh: 读不到 mihomo 端口（~/.config/mihomo/mihomo.env 不存在？）" >&2
        return 1
    end
    if lsof -nP -iTCP:$port -sTCP:LISTEN >/dev/null 2>&1
        set -l holder (lsof -nP -iTCP:$port -sTCP:LISTEN 2>/dev/null | awk 'NR==2 {print $1}')
        echo "mh: $port 已被 $holder 占用，mihomo 可能绑不上（先退出它，或改 config.yaml 的 mixed-port）" >&2
    end
    mihomo -d $dir -f $dir/config.yaml $argv
end
