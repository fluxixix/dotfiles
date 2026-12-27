function mhs --description "Run the mihomo end-to-end self-test (mihomo-selftest.sh)"
    # ~/.config/fish 是指向仓库的软链接，path resolve 还原成仓库根目录
    set -l root (path resolve (status --current-filename))
    set root (dirname (dirname (dirname $root)))
    if not test -f $root/scripts/mihomo-selftest.sh
        echo "找不到 $root/scripts/mihomo-selftest.sh" >&2
        return 1
    end
    bash $root/scripts/mihomo-selftest.sh $argv
end
