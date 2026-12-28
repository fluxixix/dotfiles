function doctor --description "诊断本机与仓库是否对得上（部署 / 端口 / 依赖 / 配置）"
    set -l script (status dirname)/../../scripts/doctor.sh
    if not test -f $script
        echo "doctor: 找不到 $script" >&2
        return 1
    end
    bash $script $argv
end
