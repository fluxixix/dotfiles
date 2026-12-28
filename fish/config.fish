set -g fish_greeting ""

# ── Environment Variables
set -gx EDITOR nvim
set -gx STARSHIP_CONFIG "$HOME/.config/starship/starship.toml"
set -gx NPM_CONFIG_USERCONFIG ~/.config/npm/npmrc
set -gx PNPM_HOME "$HOME/Library/pnpm"
set -gx OMO_SEND_ANONYMOUS_TELEMETRY 0
set -gx GOPROXY "https://goproxy.cn,direct"
set -gx GOSUMDB "sum.golang.google.cn"

# ── mihomo 端口
# 唯一真相源：~/.config/mihomo/mihomo.env（软链到仓库 mihomo/），端口只从
# 这一个文件读，不在任何地方写死字面量。读不到就当作没配代理。
function _mihomo_port --description "读出 mihomo 端口（唯一真相源 mihomo.env）"
    if set -q MIHOMO_PORT; and test -n "$MIHOMO_PORT"
        echo $MIHOMO_PORT
        return 0
    end
    set -l env_file $HOME/.config/mihomo/mihomo.env
    if test -f $env_file
        for line in (cat $env_file)
            if string match -qr '^\s*MIHOMO_PORT\s*=\s*\d+' -- $line
                echo (string replace -r '^\s*MIHOMO_PORT\s*=\s*(\d+).*$' '$1' -- $line)
                return 0
            end
        end
    end
    return 1
end

if not set -q MIHOMO_PORT
    set -l port (_mihomo_port 2>/dev/null)
    if test -n "$port"
        set -gx MIHOMO_PORT $port
    end
end

# ── Homebrew
# 默认使用官方源；需要国内镜像（例如未配置 Clash）时可临时 `HOMEBREW_MIRROR=1 bash scripts/restore.sh`，
# 或在本机 fish 中设置：set -Ux HOMEBREW_MIRROR 1（也可写入 ~/.config/fish/conf.d/local.fish）
if set -q HOMEBREW_MIRROR; and test "$HOMEBREW_MIRROR" = "1"
    set -gx HOMEBREW_API_DOMAIN    "https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles/api"
    set -gx HOMEBREW_BOTTLE_DOMAIN "https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles"
    set -gx HOMEBREW_BREW_GIT_REMOTE "https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/brew.git"
    set -gx HOMEBREW_CORE_GIT_REMOTE "https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/homebrew-core.git"
end
set -gx HOMEBREW_NO_AUTO_UPDATE 1
set -gx HOMEBREW_NO_ANALYTICS   1
set -gx HOMEBREW_MAKE_JOBS      (sysctl -n hw.logicalcpu)

# ── PATH
fish_add_path "$HOME/.asdf/shims" # asdf
fish_add_path "$HOME/.local/bin"
fish_add_path -g "$PNPM_HOME/bin"

# ── Homebrew Shell Environment
if test -x /opt/homebrew/bin/brew
    /opt/homebrew/bin/brew shellenv | source
end

# ── Interactive
if status is-interactive

    # OrbStack
    if test -f ~/.orbstack/shell/init.fish
        source ~/.orbstack/shell/init.fish 2>/dev/null
    end

    # Starship
    if command -q starship
        starship init fish | source
    end

    # Theme
    fish_config theme choose "Rosé Pine"
    # ── Abbreviations

    # General
    abbr -a c   'clear'
    abbr -a s   'exec fish'
    abbr -a v   'nvim'
    abbr -a py  'python'
    abbr -a ip  'ipconfig getifaddr en0'
    abbr -a copy 'pbcopy'
    abbr -a ports 'lsof -i -P | grep -i "listen"'
    abbr -a qc  'qoderclicn'

    # Xcode
    abbr -a xcode-clt 'sudo xcode-select -s /Library/Developer/CommandLineTools'
    abbr -a xcode-app 'sudo xcode-select -s /Applications/Xcode.app/Contents/Developer'

    # Homebrew
    abbr -a bi  'brew install'
    abbr -a bri 'brew reinstall'
    abbr -a bui 'brew uninstall --zap'
    abbr -a bs  'brew search'
    abbr -a bif 'brew info'
    abbr -a bl  'brew leaves; and brew list --cask'
    abbr -a bd  'brew deps --installed --tree'
    abbr -a bu  'brew update; and brew upgrade; and brew upgrade --cask --greedy'
    abbr -a bc  'brew autoremove; and brew cleanup --prune=all'

    # Tmux
    abbr -a ts  'tmux source-file ~/.config/tmux/tmux.conf'
    abbr -a tls 'tmux ls'
    abbr -a tn  'tmux new -s'
    abbr -a tk  'tmux kill-session -t'
    abbr -a ta  'tmux attach'
    abbr -a trw 'tmux rename-window'
    abbr -a trs 'tmux rename-session'

    # Yazi
    abbr -a yau 'ya pkg upgrade'
    abbr -a yaa 'ya pkg add'
    abbr -a yad 'ya pkg delete'
    abbr -a yal 'ya pkg list'

    # ── FZF
    set -gx FZF_DEFAULT_OPTS "\
    --height 75% \
    --layout=reverse \
    --border \
    --info=inline"

    set -g fzf_fd_opts           --hidden --follow --exclude .git
    set -g fzf_preview_dir_cmd   ls -la
    set -g fzf_preview_file_cmd  bat --style=numbers --color=always --line-range :500
    set -g fzf_diff_highlighter  delta --paging=never --features="mellow-barbet" --syntax-theme="Catppuccin Mocha"
    set -g fzf_history_time_format %d-%m-%y

    function fish_user_key_bindings
        bind \cg ripgrep_search
    end

    # 额度提醒：开新 shell 时检查一次 magpie 额度（走缓存，不打网络、不拖慢启动）
    quota_warn

    # 终端代理：本地 mihomo 在监听时，新开终端默认挂上代理环境变量
    # 当前终端临时关闭用 unproxy；想全局不自动挂：set -U fish_auto_proxy 0（恢复 set -U fish_auto_proxy 1）
    if test "$fish_auto_proxy" != "0"; and lsof -nP -iTCP:$MIHOMO_PORT -sTCP:LISTEN >/dev/null 2>&1
        proxy -q
    end

end


# Secrets (API keys etc.) live in ~/.config/fish/conf.d/secrets.fish (gitignored)
