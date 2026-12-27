function quota --description 'Show magpie quotas; `quota check` refreshes and prints warnings'
    # ~/.config/fish 是指向仓库的软链接，path resolve 还原成仓库根目录
    set -l root (path resolve (status --current-filename))
    set root (dirname (dirname (dirname $root)))
    if not test -f $root/scripts/quota-check.sh
        echo "找不到 $root/scripts/quota-check.sh" >&2
        return 1
    end
    if test "$argv[1]" = check
        bash $root/scripts/quota-check.sh --fresh
    else
        bash $root/scripts/quota-check.sh --status
    end
end
