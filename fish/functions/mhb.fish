function mhb --description "Benchmark mihomo nodes against GitHub and switch to the fastest"
    set -l root (path resolve (status --current-filename))
    set root (dirname (dirname (dirname $root)))
    if not test -f $root/scripts/mihomo-bench.sh
        echo "找不到 $root/scripts/mihomo-bench.sh" >&2
        return 1
    end
    bash $root/scripts/mihomo-bench.sh $argv
end
