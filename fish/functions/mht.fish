function mht --description "Test the mihomo config"
    set -l dir $HOME/.config/mihomo
    if not test -f $dir/config.yaml
        echo "mht: 找不到 $dir/config.yaml（先跑 scripts/restore.sh 软链配置）" >&2
        return 1
    end
    mihomo -t -d $dir -f $dir/config.yaml $argv
end
