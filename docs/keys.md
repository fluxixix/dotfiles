# 键位与 Fish 速查

> 本文是 [dotfiles](../README.md) 的详细文档：完整的键位表、Fish 缩写与函数速查。

## ⌨️ 快捷键总览

修饰键记号：`⌘` = Command，`⌃` = Control，`⌥` = Option/Alt，`⇧` = Shift；Neovim 的前缀 `<leader>` 为 `Space`。各应用统一围绕 Vim 的 `h/j/k/l` 方向体系：终端分屏、tmux、Neovim 与 Yazi 尽量保持同一方向语义。下表只列自定义与高频默认键位，完整列表见 Ghostty 默认键位、tmux `prefix ?`、Neovim `<leader>fk`（which-key）和 Yazi `~` / `F1` 帮助。

| 应用 | 操作 | 键位 | 说明 |
| --- | --- | --- | --- |
| Ghostty | 新建分屏 | `⌘⇧h/j/k/l` | 左 / 下 / 上 / 右新建分屏 |
| Ghostty | 切换分屏焦点 | `⌃⇧h/j/k/l` | 向对应方向的分屏移动 |
| Ghostty | 调整分屏大小 | `⌥⇧h/j/k/l` | 与焦点移动同一方向体系，每次调整 10 |
| Ghostty | 均分分屏 | `⌥⇧=` | 与 resize 使用同一组修饰键 |
| Ghostty | 最大化 / 还原分屏 | `⌘⇧Enter` | Ghostty 默认的 split zoom |
| Ghostty | 全局 Quick Terminal | `⌃⌥T` | 任意应用中唤起；`global` 级别 |
| Ghostty | 新建 / 关闭标签 | `⌘T` / `⌘W` | 关闭当前终端 surface |
| Ghostty | 标签切换 | `⌘⇧[` / `⌘⇧]`，`⌘1`–`⌘9` | 前后标签 / 跳到指定标签 |
| Ghostty | 新建 / 关闭窗口 | `⌘N` / `⌘⇧W` | — |
| Ghostty | 搜索 / 退出搜索 | `⌘F` / `⌘⇧F` | 终端内容搜索 |
| Ghostty | 全屏 | `⌘⌃F` | — |
| Ghostty | 命令面板 | `⌘⇧P` | — |
| Ghostty | 打开 / 重载配置 | `⌘,` / `⌘⇧,` | 重载后新键位立即生效 |
| tmux | 左右分屏 | `prefix \|` | 竖线对应垂直分隔线，继承当前 pane 路径 |
| tmux | 上下分屏 | `prefix -` | 横线对应水平分隔线，继承当前 pane 路径 |
| tmux | 新建窗口 | `prefix c` | 继承当前 pane 路径 |
| tmux | 调整大小模式 | `prefix r` → `h/j/k/l` | 进入时显示提示；`q` 或 `Esc` 退出 |
| tmux | 重载配置 | `prefix R` | `source-file` 当前 `tmux.conf` |
| tmux | 缩放 / 关闭 pane | `prefix z` / `prefix x` | — |
| tmux | 关闭窗口 | `prefix &` | — |
| tmux | 复制模式 / 粘贴 | `prefix [` / `prefix ]` | 复制模式为 vi 键位：`v` 选择、`⌃V` 矩形选择、`y` 复制 |
| tmux | 帮助 / 按键列表 | `prefix ?` | — |
| tmux | 跨 tmux 与 Neovim 移动 | `⌃h/j/k/l` | 由 `vim-tmux-navigator` 处理，不再绑定 `⌃←` / `⌃→` |
| Neovim | 打开 Yazi（当前文件位置） | `<leader>yy` | 普通 / 可视模式 |
| Neovim | 打开 Yazi（cwd） | `<leader>yc` | 在 Neovim 工作目录打开 |
| Neovim | 恢复上次 Yazi 会话 | `<leader>yr` | 切换回最后一次 Yazi 会话 |
| Neovim | 切换 Markdown 渲染预览 | `<leader>mp` | 仅 Markdown 文件生效；普通模式渲染，插入模式自动显示原文 |
| Neovim | 上下分屏 / 左右分屏 | `<leader>-` / `<leader>\|` | 符号对应分隔线 |
| Neovim | 窗口焦点 | `⌃h/j/k/l` | 在 Neovim 分屏与 tmux pane 间移动 |
| Neovim | 调整分屏大小 | `⌥h/j/k/l` | 四个方向一致；支持计数，如 `2⌥l` |
| Neovim | 上一个 / 下一个 buffer | `H` / `L` | 支持计数；AstroNvim 默认的 `[b` / `]b` 同样可用 |
| Neovim | 选择 buffer / 关闭 buffer | `<leader>bb` / `<leader>c` | `<leader>C` 强制关闭 |
| Neovim | 保存 / 退出 | `<leader>w` / `<leader>q` | `<leader>Q` 退出全部 |
| Neovim | 查找文件 / 键位 / 当前词 | `<leader>ff` / `<leader>fk` / `<leader>fc` | which-key 可发现全部 `<leader>` 分组 |
| Neovim | 文件浏览器 / 切换注释 | `<leader>e` / `<leader>/` | 默认 Neotree 与注释映射 |
| Neovim | 切换终端 | `⌃'` | AstroNvim 默认 `ToggleTerm` |
| Yazi | 导航 | `h` / `j` / `k` / `l` | 父目录 / 下 / 上 / smart-enter |
| Yazi | 目录历史 | `H` / `L` | 后退 / 前进目录 |
| Yazi | 列表首尾 / 翻页 | `gg` / `G`，`⌃u` / `⌃d`，`⌃b` / `⌃f` | 顶部 / 底部、半页、整页 |
| Yazi | 打开 | `Enter` / `o` / `O` | 打开选中项 / 打开 / 交互式选择打开方式 |
| Yazi | 选中 | `Space` / `⌃A` / `⌃R` / `v` / `V` | 切换并下移 / 全选 / 反选 / 可视模式 / 反向可视 |
| Yazi | 复制 / 剪切 / 粘贴 | `y` / `x` / `p`，`P` | `P` 为覆盖粘贴 |
| Yazi | 垃圾箱 / 永久删除 | `d` / `D` | — |
| Yazi | 新建 / 重命名 | `a` / `r` | 新建时以 `/` 结尾创建目录 |
| Yazi | 搜索名称 / 内容 | `s` / `S` | 分别调用 `fd` / `rg` |
| Yazi | 查找 | `/` / `?`，`n` / `N` | 查找下一个 / 上一个及其跳转 |
| Yazi | 过滤 | `f` | 按文件名过滤当前列表 |
| Yazi | 隐藏文件 | `.` | 切换显示隐藏文件 |
| Yazi | 标签 | `t t` 新建，`[` / `]` 切换，`1`–`9` 直达 | `w` 打开任务管理器 |
| Yazi | 帮助 / 退出 | `~` 或 `F1` / `q` | `Q` 退出且不输出 cwd 文件，`⌃C` 关闭标签 |
| Fish | Ripgrep 实时搜索 | `⌃G` | 调用 `ripgrep_search`，用 ripgrep + fzf 搜索当前目录 |
| Fish | 在编辑器中打开匹配 | `⌃O`（fzf 内） | 以 `$EDITOR +行号 文件` 打开，默认 Neovim |
| Fish | fzf.fish 目录 / Git 历史 | `⌃⌥F` / `⌃⌥L` | 默认绑定，同时覆盖 default 与 insert 模式 |
| Fish | fzf.fish Git 状态 / 进程 | `⌃⌥S` / `⌃⌥P` | 默认绑定 |
| Fish | fzf.fish 历史 / 变量 | `⌃R` / `⌃V` | 默认绑定 |
| btop | 列表导航 | `h/j/k/l`（或方向键） | 左 / 下 / 上 / 右 |
| btop | 首尾跳转 | `g` / `G` | 顶部 / 底部 |
| btop | 帮助 / 结束进程 | `H` / `K` | 需按住 Shift，因为 `h` / `k` 在 `vim_keys` 下用于导航 |
| btop | 主菜单 / 切换预设 | `m` / `p` | — |
| btop | 退出 | `q` | — |

几点补充：

- Ghostty 已用 `unbind` 清掉被替代的默认分屏键：`⌘D`、`⌘⇧D`、`⌘⌥方向键`、`⌘⌃方向键`、`⌘⌃=`；并移除了 `⌃F` 的 zoom 绑定，保证每个分屏动作只有一套入口，且 `⌃F` / `⌃⌥L` 不再被终端截获。
- tmux 前缀键为 `⌃A`（连按两次 `⌃A` 向当前程序发送字面 `⌃A`）。
- Neovim 自定义映射集中在 `nvim/lua/plugins/mappings.lua` 与 `yazi.lua`；`⌃←/→/↑/↓` 已显式解除映射，分别交还系统与常规窗口行为；Yazi 入口统一在 `<leader>y` 分组，避免与分屏操作混用。
- Yazi 只覆盖了 `l` 为 `smart-enter`（目录进入 / 文件打开），其余沿用默认；`smart-enter` 已开启 `open_multi`：有选中文件时 `l` 与 `Enter` 一样打开全部选中项，无选中时打开 hovered 文件。
- btop 开启 `vim_keys = true`，与 Vim / Yazi 的 `h/j/k/l` 保持一致。
- `⌃G` 定义在 `fish/config.fish` 的 `fish_user_key_bindings` 中；`⌃⌥L` 与 `⌃F` 已不再被 Ghostty 拦截。
- 本仓库只管理上述终端与命令行应用的配置；通过 `Brewfile` 安装的 GUI 应用快捷键以及 macOS 系统级快捷键不在仓库内。

### Fish 缩写

缩写定义在 `fish/config.fish` 中：

| 缩写 | 展开为 |
| --- | --- |
| `c` | `clear` |
| `s` | `exec fish` |
| `v` | `nvim` |
| `py` | `python` |
| `ip` | `ipconfig getifaddr en0` |
| `copy` | `pbcopy` |
| `ports` | `lsof -i -P \| grep -i "listen"` |
| `qc` | `qoderclicn` |
| `xcode-clt` | `sudo xcode-select -s /Library/Developer/CommandLineTools` |
| `xcode-app` | `sudo xcode-select -s /Applications/Xcode.app/Contents/Developer` |
| `bi` / `bri` / `bui` | `brew install` / `brew reinstall` / `brew uninstall --zap` |
| `bs` / `bif` | `brew search` / `brew info` |
| `bl` | `brew leaves; and brew list --cask` |
| `bd` | `brew deps --installed --tree` |
| `bu` | `brew update; and brew upgrade; and brew upgrade --cask --greedy` |
| `bc` | `brew autoremove; and brew cleanup --prune=all` |
| `ts` / `tls` / `tn` / `tk` / `ta` | `tmux source-file ~/.config/tmux/tmux.conf` / `tmux ls` / `tmux new -s` / `tmux kill-session -t` / `tmux attach` |
| `trw` / `trs` | `tmux rename-window` / `tmux rename-session` |
| `yau` / `yaa` / `yad` / `yal` | `ya pkg upgrade` / `ya pkg add` / `ya pkg delete` / `ya pkg list` |

### Fish 函数

| 命令 | 功能 |
| --- | --- |
| `y` | 打开 Yazi，退出后切换到其中选定的目录 |
| `u` | 统一更新全局工具、应用、tmux 与 Yazi 插件，并执行清理 |
| `proxy` | 开启终端代理环境变量（大小写 `http_proxy`/`https_proxy`/`all_proxy` 全设 + `NO_PROXY` 排除本机；`-q` 静默不打印；端口没监听会先提示） |
| `unproxy` | 关闭当前终端的代理（清掉 `proxy` 设的所有大小写变量，不影响 mihomo 后台进程） |
| `px` | 切换终端代理环境变量（未开启则调用 `proxy`，已开启则调用 `unproxy`） |
| `quota` | 查看 magpie 各 provider 的额度概览；`quota check` 忽略缓存重新查一次，只在超阈值时打印警告 |
| `usage` | 查看 magpie 用量统计（tokens / 花费 / 模型 / agent / 每日趋势），可带 `today`、`7d`、`30d`、`all`、`--days N`、`--last 24h` |
| `doctor` | 诊断本机与仓库是否对得上：部署软链、端口口径、依赖版本漂移、配置可加载、秘密文件权限；带 `--quick` 跳过慢检查 |

← 返回 [dotfiles 主页](../README.md)

