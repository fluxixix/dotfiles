function usage --description 'Show magpie usage (tokens and cost) as a styled table'
    # ~/.config/fish 是指向仓库的软链接，path resolve 还原成仓库根目录
    set -l root (path resolve (status --current-filename))
    set root (dirname (dirname (dirname $root)))
    if not test -f $root/scripts/usage.sh
        echo "找不到 $root/scripts/usage.sh" >&2
        return 1
    end
    bash $root/scripts/usage.sh $argv
end
