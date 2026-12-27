function quota_warn --description 'Warn in the terminal when a magpie quota is running low'
    # ~/.config/fish 是指向仓库的软链接，path resolve 还原成仓库根目录
    set -l root (path resolve (status --current-filename))
    set root (dirname (dirname (dirname $root)))
    test -f $root/scripts/quota-check.sh; or return 0
    # 脚本自己走缓存；失败也不打扰开 shell
    bash $root/scripts/quota-check.sh
    return 0
end
