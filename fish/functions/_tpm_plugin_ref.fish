function _tpm_plugin_ref --description "查 tmux 插件在 tmux.conf 里钉住的版本"
    # tmux.conf 的 @plugin 'owner/repo#ref' 是插件版本的唯一真相源，
    # 这里按插件目录名（仓库 basename）反查它钉的是哪个 ref。
    set -l name $argv[1]
    set -l conf ~/.config/tmux/tmux.conf
    test -f $conf; or return 1

    for line in (grep -E "^set -g @plugin '" $conf)
        set -l spec (string replace -r "^set -g @plugin '(.*)'\$" '$1' -- $line)
        string match -q -r '#' -- $spec; or continue
        set -l repo (string replace -r '#.*$' '' -- $spec)
        set -l ref (string replace -r '^[^#]*#' '' -- $spec)
        if test (path basename $repo) = $name
            echo $ref
            return 0
        end
    end
    return 1
end
