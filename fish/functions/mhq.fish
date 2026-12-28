function mhq --description "Show the proxy provider's traffic package usage"
    set -l root (path resolve (status --current-filename))
    set root (dirname (dirname (dirname $root)))
    if not test -f $root/scripts/mihomo-quota.sh
        echo "找不到 $root/scripts/mihomo-quota.sh" >&2
        return 1
    end
    bash $root/scripts/mihomo-quota.sh $argv
end
