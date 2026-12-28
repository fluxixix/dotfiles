<div align="center">

# dotfiles

**Apple Silicon macOS 的个人配置仓库**

终端 `Ghostty` · Shell `Fish` · 编辑器 `Neovim` · 提示符 `Starship` · 包管理 `Homebrew`

一份「手写配置进仓库，插件主题交给包管理器」的 dotfiles。

[![macOS](https://img.shields.io/badge/macOS-Apple%20Silicon-000000?style=flat-square&logo=apple&logoColor=white)](https://www.apple.com/macos/)
[![Shell](https://img.shields.io/badge/shell-fish-4aae47?style=flat-square)](https://fishshell.com/)
[![Editor](https://img.shields.io/badge/editor-Neovim-57A143?style=flat-square&logo=neovim&logoColor=white)](https://neovim.io/)
[![Terminal](https://img.shields.io/badge/terminal-Ghostty-3D5A80?style=flat-square)](https://ghostty.org/)
[![Homebrew](https://img.shields.io/badge/packages-Homebrew-FBB040?style=flat-square&logo=homebrew&logoColor=white)](https://brew.sh/)
[![Last commit](https://img.shields.io/github/last-commit/fluxixix/dotfiles?style=flat-square)](https://github.com/fluxixix/dotfiles/commits/main)
[![Stars](https://img.shields.io/github/stars/fluxixix/dotfiles?style=flat-square&color=yellow)](https://github.com/fluxixix/dotfiles/stargazers)
[![CI](https://img.shields.io/github/actions/workflow/status/fluxixix/dotfiles/ci.yml?branch=main&style=flat-square&label=CI)](https://github.com/fluxixix/dotfiles/actions/workflows/ci.yml)

</div>

## 📖 目录

- [快速开始](#-快速开始)
- [目录结构](#-目录结构)
- [技术栈](#-技术栈)
- [部署流程](#-部署流程)
- [配置怎么落到 `~/.config`](#-配置怎么落到-config)
- [快捷键总览](#️-快捷键总览)
- [额度提醒](#-额度提醒)
- [用量统计](#-用量统计)
- [终端代理](#-终端代理)
- [更新与维护](#-更新与维护)
- [本地校验](#-本地校验)
- [设计取舍](#-设计取舍)

## 🚀 快速开始

前置条件（全新 macOS 可跳过，直接看下面的 `setup.sh`）：

- 已安装 Homebrew 与 Git
- 配置好 GitHub / Gitee SSH 访问（`scripts/setup.sh` 可代为生成密钥并写入 `~/.ssh/config`；首次使用需先在 GitHub 与 Gitee 添加公钥）

### 新机第一次：从零执行 setup.sh

`setup.sh` 会依次检查 Xcode CLT、配置 GitHub / Gitee SSH、安装 Homebrew（支持 `HOMEBREW_MIRROR=1` 走 TUNA 镜像）、安装 Git、克隆 `~/dotfiles`，最后调用 `restore.sh`：

```sh
# GitHub 可直连时
curl -fsSL https://raw.githubusercontent.com/fluxixix/dotfiles/main/scripts/setup.sh -o /tmp/setup.sh && bash /tmp/setup.sh
# 无法直连 GitHub 时走镜像（ghproxy.net，可用 GITHUB_PROXY 覆盖）
curl -fsSL https://ghproxy.net/https://raw.githubusercontent.com/fluxixix/dotfiles/main/scripts/setup.sh -o /tmp/setup.sh && bash /tmp/setup.sh
```

### 已经克隆仓库 / 只想部署配置

建议克隆到 `~/dotfiles`（`scripts/setup.sh` 固定按 `$HOME/dotfiles` 操作）：

```sh
git clone git@github.com:fluxixix/dotfiles.git ~/dotfiles
bash ~/dotfiles/scripts/restore.sh
```

只想手动链接、不跑完整脚本的话，等价的 Fish 写法如下（目录清单与 `restore.sh` 一致）：

```fish
mkdir -p ~/.config
for dir in bat btop defi fish ghostty git kaku mihomo npm nvim pip starship tmux uv yazi
    ln -s ~/dotfiles/$dir ~/.config/$dir
end
```

Yazi 的插件与风味不在仓库内，`restore.sh` 会在 `brew bundle` 之后自动执行 `ya pkg install` 恢复。

Homebrew 的 `magpie` Cask 只安装 `/Applications/magpie.app`，不提供命令行入口；`restore.sh` 会在 `brew bundle` 之后把 `/Applications/magpie.app/Contents/MacOS/magpie` 软链接到 `~/.local/bin/magpie`（`~/.local/bin` 已在 Fish `PATH` 中），使 `magpie`、`magpie tui` 等命令可直接使用。

敏感变量（如 API Key）放在 `~/.config/fish/conf.d/secrets.fish`（权限 `600`，已被 `.gitignore` 忽略，Fish 自动加载），仓库只保留 `fish/secrets.example.fish` 模板；`restore.sh` 会在该文件不存在时从模板创建并设为 `600`。

国内网络 / 未配置 Clash 时：

- **Homebrew 默认使用官方源**；只有在设置了 `HOMEBREW_MIRROR=1` 时才启用清华 TUNA 镜像（`HOMEBREW_BREW_GIT_REMOTE` / `HOMEBREW_CORE_GIT_REMOTE` / `HOMEBREW_API_DOMAIN` / `HOMEBREW_BOTTLE_DOMAIN`）：
  - 新机首次安装时临时开启：
    ```bash
    HOMEBREW_MIRROR=1 bash /tmp/setup.sh
    ```
  - 已克隆仓库后更新/恢复时临时开启：
    ```bash
    HOMEBREW_MIRROR=1 bash ~/dotfiles/scripts/setup.sh
    HOMEBREW_MIRROR=1 bash ~/dotfiles/scripts/restore.sh
    ```
  - 或本机持久化：`set -Ux HOMEBREW_MIRROR 1`（fish universal 变量），或写入 `~/.config/fish/conf.d/local.fish`（与 `secrets.fish` 同目录，已被 `.gitignore` 忽略）：
    ```fish
    set -gx HOMEBREW_MIRROR 1
    ```
  - 默认关闭是因为清华/USTC 的 bottle 清单对刚更新的 formula 有同步延迟，开启后个别 `brew install` 可能报 manifest 找不到
- `scripts/setup.sh` 的 Homebrew 安装脚本优先直连 GitHub，不可用时自动回退到 `GITHUB_PROXY`（默认 `https://ghproxy.net/`，可覆盖）；无法直连 GitHub 时克隆 dotfiles、TPM、Fisher 以及 Yazi 包会自动走 `GITHUB_PROXY`
- 包管理镜像：npm / pnpm 使用 npmmirror（`npm/npmrc`）；pip 与 uv 使用清华 PyPI 镜像（`pip/pip.conf`、`uv/uv.toml`）；Go 使用 `GOPROXY=https://goproxy.cn,direct`、`GOSUMDB=sum.golang.google.cn`（`fish/config.fish`）
- Homebrew Cask（如从 GitHub Releases 下载的 App）和 Neovim 首次启动安装插件仍可能需要 Clash；`bash scripts/check-brewfile.sh --fetch` 可提前验证下载资源

## 📁 目录结构

| 目录 / 文件 | 内容 |
| --- | --- |
| [bat/](bat/) | bat 配置（默认 `--theme="Catppuccin Mocha"`，主题由 bat 内置提供） |
| [btop/](btop/) | btop 资源监视器配置（`btop.conf`，greyscale 主题、`vim_keys`、预设布局） |
| [defi/](defi/) | Defi 窗口管理器配置（`config.toml`：外边距 8px、手势总览、菜单栏图标样式） |
| [fish/](fish/) | `config.fish`（环境变量、PATH、缩写、fzf、7890 在监听时自动挂终端代理）、`functions/`（`u`、`y`、`proxy`、`unproxy`、`px`、`ripgrep_search`、`quota`、`quota_warn`、`usage`、`mh`、`mht`、`mhs`、`mhb`、`mhq`）、`secrets.example.fish` 模板与 `themes/`（Rosé Pine 主题）；`fish_plugins` 为 Fisher 插件清单 |
| [ghostty/](ghostty/) | Ghostty 终端配置（字体、主题、窗口、键位、剪贴板）与 `shaders/` 自定义光标着色器 |
| [git/](git/) | 用户信息、Delta（含内联 `mellow-barbet` 主题）、同步策略与全局忽略（`config`、`ignore`）；`http.proxy` 指向 mihomo 7890，让 HTTPS 协议的 git remote 走代理 |
| [kaku/](kaku/) | Kaku 终端的 Lua 配置（`kaku.lua`，WezTerm 兼容 API）；其余文件由 Kaku 托管，不入库 |
| [mihomo/](mihomo/) | mihomo 代理基础配置（`config.yaml`：`mixed-port 7890`、国内直连 + `MATCH,PROXY` 兜底、`AUTO` url-test 组按延迟自动选节点）；`mihomo.env` 是端口的唯一真相源；`proxies.yaml`（节点，含凭证）与 Geo 数据 / 缓存不入库 |
| [npm/](npm/) | npm / pnpm 配置（`npmrc`，npmmirror 镜像与缓存路径） |
| [nvim/](nvim/) | 基于 lazy.nvim 的 AstroNvim v7 配置（`init.lua`、`lua/`、`lazy-lock.json`） |
| [pip/](pip/) | pip 配置（`pip.conf`，清华 PyPI 镜像） |
| [scripts/](scripts/) | 部署、校验、代理与 magpie 展示脚本（`setup.sh`、`restore.sh`、`ci-check.sh`、`check-brewfile.sh`、`mihomo-setup.sh`、`mihomo-selftest.sh`、`mihomo-bench.sh`、`mihomo-quota.sh`、`sub2clash.py`、`quota-check.sh`、`usage.sh`、`purge-opencode-sessions.sh`）；`privacy-*.sh` 由 privacy.sexy 生成，不入库 |
| [ssh/](ssh/) | SSH 配置模板（`config`）：`~/.ssh/config` 软链到它，含 GitHub 的 `ProxyCommand`（SSH 走 mihomo）；密钥本身不入库 |
| [starship/](starship/) | Starship 提示符及各模块符号（`starship.toml`） |
| [tmux/](tmux/) | `tmux.conf`（前缀键、Catppuccin 状态栏、TPM 插件） |
| [uv/](uv/) | uv 配置（`uv.toml`，清华 PyPI 镜像） |
| [yazi/](yazi/) | 文件管理器配置（`init.lua`、`keymap.toml`、`theme.toml`、`yazi.toml`、`package.toml`） |
| [Brewfile](Brewfile) | Homebrew Formula 与 Cask 依赖清单 |

`yazi/plugins/`、`yazi/flavors/`、`fish/completions/`、`fish/conf.d/`（本机的 `secrets.fish`、`local.fish` 放这里）、`tmux/plugins/` 及部分 Fisher/fzf 生成的函数已在 `.gitignore` 中排除，需要由对应包管理器恢复；`kaku/` 下除 `kaku.lua` 外的全部内容（`assistant.toml` 含密钥、AI 会话与记忆、`fish/`、`tmux/` 集成、运行状态）同样被排除，由 `kaku init` 恢复；`scripts/privacy-*.sh` 是 privacy.sexy 生成的产物，同样不入库。

## 🧰 技术栈

| 场景 | 选了谁 | 配置位置 |
| --- | --- | --- |
| 终端 | Ghostty（默认，含自定义光标着色器） | [ghostty/](ghostty/) |
| 终端（可选） | Kaku（WezTerm 系，AI 状态 / 远程 / `kaku cli`） | [kaku/](kaku/) |
| 窗口管理 | Defi（平铺式窗口管理器，来自 `qeude/tap`） | [defi/](defi/) |
| Shell | Fish + Fisher 插件 | [fish/](fish/) |
| 提示符 | Starship | [starship/](starship/) |
| 多路复用 | tmux（前缀键 `Ctrl-A`）+ TPM | [tmux/](tmux/) |
| 编辑器 | Neovim（AstroNvim v7，lazy.nvim 管理） | [nvim/](nvim/) |
| 文件管理 | Yazi、bat | [yazi/](yazi/)、[bat/](bat/) |
| 搜索 | fd + ripgrep + fzf（`Ctrl-G` 实时搜索） | [fish/functions/](fish/functions/) |
| 版本控制 | git + Delta + gh | [git/](git/) |
| 语言运行时 | Go、Node（npm/pnpm）、Python（uv + asdf） | [Brewfile](Brewfile) |

完整的软件清单都在 [Brewfile](Brewfile) 里，包含 Homebrew formula 与 Cask 应用。

## 🔗 部署流程

```mermaid
flowchart TD
    A["git clone → ~/dotfiles"] --> B["bash scripts/restore.sh"]
    B --> C["准备：创建 ~/.config 与 ~/.hushlogin"]
    C --> D["软链接 15 个配置目录到 ~/.config"]
    D --> D2["链接 ssh/config 到 ~/.ssh/config"]
    D2 --> E["brew trust + brew bundle --file=~/dotfiles/Brewfile"]
    E --> F["链接 magpie CLI 到 ~/.local/bin/magpie"]
    F --> G["ya pkg install 恢复 Yazi 插件"]
    G --> G2["kaku init --shell fish 安装 Kaku 集成"]
    G2 --> H["克隆 TPM 并 install_plugins"]
    H --> I["创建 secrets.fish 模板（600）"]
    I --> J["写入 /etc/shells 并 chsh 切换 Fish"]
    J --> K["引导 Fisher 并 fisher update"]
    K --> Z["完成"]
    style A fill:#4aae47,color:#fff
    style Z fill:#3d5a80,color:#fff
```

脚本以 `set -Eeuo pipefail` 运行，任一步失败即中止；只有软链接步骤例外——目标已被非软链接的现有文件或目录占用时会警告并跳过，继续执行后续步骤。

需要手动完成或授权的环节：

- 写入 `/etc/shells` 与 `chsh` 需要 `sudo` 授权。
- 首次使用需在 GitHub 与 Gitee 添加公钥（`setup.sh` 会生成密钥并复制公钥到剪贴板）。
- `~/.config/fish/conf.d/secrets.fish` 中的 API Key 需要手动填入或从安全备份恢复。
- `gh auth login`、Magpie 的 provider 配置与 OpenCode / Codex 的账号登录不在 dotfiles 里，需要在新机重新配置。
- Kaku 的 AI 助手（`kaku ai`）默认关闭，需要时自行开启。远程访问在 `kaku/kaku.lua` 里已开启（`config.remote = { enabled = true }`，等价于 `kaku remote` 开启）：本机页面只监听 `127.0.0.1:9988`，但 `tunnel` 默认 `true`，外网设备可经官方中继接入（仍需先配对浏览器；`kaku remote devices` 查看、`kaku remote revoke <id>` 撤销、`kaku remote off` 关闭并改写该配置）。不想在新机默认开启就把它改回 `false`；`assistant.toml` 含密钥，不入库。
- Homebrew 安装脚本、Cask 下载 GitHub Releases 以及 Neovim 首次安装插件可能需要网络代理（或先开启 `HOMEBREW_MIRROR=1`）。

## 📂 配置怎么落到 `~/.config`

仓库按「一个工具一个目录」组织，部署时每个目录对应一个软链接，工具直接读 `~/.config/<工具>/`：

```mermaid
flowchart LR
    A["~/dotfiles/&lt;工具&gt;/<br/>手写配置入仓库"] -- "ln -s" --> B["~/.config/&lt;工具&gt;/<br/>工具实际读取"]
    P["插件 / 主题 / 补全"] -- "Fisher · TPM · ya pkg · lazy.nvim" --> B
    style A fill:#4aae47,color:#fff
    style B fill:#3d5a80,color:#fff
    style P fill:#f0a500,color:#000
```

这样改配置就是改仓库文件，`git status` 立刻能看到改动；反过来 `git pull` 之后也无需重新部署。

Kaku 同样整目录软链（`~/.config/kaku` → `kaku/`），但只有 `kaku.lua` 入库：Kaku 会往同一目录写 `assistant.toml`、AI 会话与记忆、`fish/` 与 `tmux/` 集成以及运行状态，这些都由 `.gitignore` 排除、由 `kaku init` 重新生成。

## ⌨️ 快捷键总览

修饰键记号：`⌘` = Command，`⌃` = Control，`⌥` = Option/Alt，`⇧` = Shift；Neovim 的前缀 `<leader>` 为 `Space`。各应用统一围绕 Vim 的 `h/j/k/l` 方向体系：终端分屏、tmux、Neovim 与 Yazi 尽量保持同一方向语义。下表只列自定义与高频默认键位，完整列表见 Ghostty 默认键位、tmux `prefix ?`、Neovim `<leader>fk`（which-key）和 Yazi `~` / `F1` 帮助。

### Ghostty

| 操作 | 键位 | 说明 |
| --- | --- | --- |
| 新建分屏 | `⌘⇧h/j/k/l` | 左 / 下 / 上 / 右新建分屏 |
| 切换分屏焦点 | `⌃⇧h/j/k/l` | 向对应方向的分屏移动 |
| 调整分屏大小 | `⌥⇧h/j/k/l` | 与焦点移动同一方向体系，每次调整 10 |
| 均分分屏 | `⌥⇧=` | 与 resize 使用同一组修饰键 |
| 最大化 / 还原分屏 | `⌘⇧Enter` | Ghostty 默认的 split zoom |
| 全局 Quick Terminal | `⌃⌥T` | 任意应用中唤起；`global` 级别 |
| 新建标签 / 关闭标签 | `⌘T` / `⌘W` | 关闭当前终端 surface |
| 标签切换 | `⌘⇧[` / `⌘⇧]`，`⌘1`–`⌘9` | 前后标签 / 跳到指定标签 |
| 新建窗口 / 关闭窗口 | `⌘N` / `⌘⇧W` | — |
| 搜索 / 退出搜索 | `⌘F` / `⌘⇧F` | 终端内容搜索 |
| 全屏 | `⌘⌃F` | — |
| 命令面板 | `⌘⇧P` | — |
| 打开 / 重载配置 | `⌘,` / `⌘⇧,` | 重载后新键位立即生效 |

已用 `unbind` 清掉被替代的默认分屏键：`⌘D`、`⌘⇧D`、`⌘⌥方向键`、`⌘⌃方向键`、`⌘⌃=`；并移除了 `⌃F` 的 zoom 绑定，保证每个分屏动作只有一套入口，且 `⌃F` / `⌃⌥L` 不再被终端截获。

### tmux

前缀键为 `⌃A`（连按两次 `⌃A` 向当前程序发送字面 `⌃A`）。

| 操作 | 键位 | 说明 |
| --- | --- | --- |
| 左右分屏 | `prefix \|` | 竖线对应垂直分隔线，继承当前 pane 路径 |
| 上下分屏 | `prefix -` | 横线对应水平分隔线，继承当前 pane 路径 |
| 新建窗口 | `prefix c` | 继承当前 pane 路径 |
| 调整大小模式 | `prefix r` → `h/j/k/l` | 进入时显示提示；`q` 或 `Esc` 退出 |
| 重载配置 | `prefix R` | `source-file` 当前 `tmux.conf` |
| 缩放 / 关闭 pane | `prefix z` / `prefix x` | — |
| 关闭窗口 | `prefix &` | — |
| 复制模式 / 粘贴 | `prefix [` / `prefix ]` | 复制模式为 vi 键位：`v` 选择、`⌃V` 矩形选择、`y` 复制 |
| 帮助 / 按键列表 | `prefix ?` | — |
| 跨 tmux 与 Neovim 移动 | `⌃h/j/k/l` | 由 `vim-tmux-navigator` 处理，不再绑定 `⌃←` / `⌃→` |

### Neovim（AstroNvim v7）

`<leader>` 为 `Space`；自定义映射集中在 `nvim/lua/plugins/mappings.lua` 与 `yazi.lua`。

| 操作 | 键位 | 说明 |
| --- | --- | --- |
| 打开 Yazi（当前文件位置） | `<leader>yy` | 普通 / 可视模式 |
| 打开 Yazi（cwd） | `<leader>yc` | 在 Neovim 工作目录打开 |
| 恢复上次 Yazi 会话 | `<leader>yr` | 切换回最后一次 Yazi 会话 |
| 切换 Markdown 渲染预览 | `<leader>mp` | 仅 Markdown 文件生效；普通模式渲染，插入模式自动显示原文 |
| 上下分屏 / 左右分屏 | `<leader>-` / `<leader>\|` | 符号对应分隔线 |
| 窗口焦点 | `⌃h/j/k/l` | 在 Neovim 分屏与 tmux pane 间移动 |
| 调整分屏大小 | `⌥h/j/k/l` | 四个方向一致；支持计数，如 `2⌥l` |
| 上一个 / 下一个 buffer | `H` / `L` | 支持计数；AstroNvim 默认的 `[b` / `]b` 同样可用 |
| 选择 buffer / 关闭 buffer | `<leader>bb` / `<leader>c` | `<leader>C` 强制关闭 |
| 保存 / 退出 | `<leader>w` / `<leader>q` | `<leader>Q` 退出全部 |
| 查找文件 / 键位 / 当前词 | `<leader>ff` / `<leader>fk` / `<leader>fc` | which-key 可发现全部 `<leader>` 分组 |
| 文件浏览器 / 切换注释 | `<leader>e` / `<leader>/` | 默认 Neotree 与注释映射 |
| 切换终端 | `⌃'` | AstroNvim 默认 `ToggleTerm` |

`⌃←/→/↑/↓` 已显式解除映射，分别交还系统与常规窗口行为；Yazi 入口统一在 `<leader>y` 分组，避免与分屏操作混用。

### Yazi

只覆盖了 `l` 为 `smart-enter`（目录进入 / 文件打开），其余沿用 Yazi 默认。`smart-enter` 已开启 `open_multi`：有选中文件时 `l` 与 `Enter` 一样打开全部选中项，无选中时打开 hovered 文件。

| 操作 | 键位 | 说明 |
| --- | --- | --- |
| 导航 | `h` / `j` / `k` / `l` | 父目录 / 下 / 上 / smart-enter |
| 目录历史 | `H` / `L` | 后退 / 前进目录 |
| 列表首尾 / 翻页 | `gg` / `G`，`⌃u` / `⌃d`，`⌃b` / `⌃f` | 顶部 / 底部、半页、整页 |
| 打开 | `Enter` / `o` / `O` | 打开选中项 / 打开 / 交互式选择打开方式 |
| 选中 | `Space` / `⌃A` / `⌃R` / `v` / `V` | 切换并下移 / 全选 / 反选 / 可视模式 / 反向可视 |
| 复制 / 剪切 / 粘贴 | `y` / `x` / `p`，`P` | `P` 为覆盖粘贴 |
| 垃圾箱 / 永久删除 | `d` / `D` | — |
| 新建 / 重命名 | `a` / `r` | 新建时以 `/` 结尾创建目录 |
| 搜索名称 / 内容 | `s` / `S` | 分别调用 `fd` / `rg` |
| 查找 | `/` / `?`，`n` / `N` | 查找下一个 / 上一个及其跳转 |
| 过滤 | `f` | 按文件名过滤当前列表 |
| 隐藏文件 | `.` | 切换显示隐藏文件 |
| 标签 | `t t` 新建，`[` / `]` 切换，`1`–`9` 直达 | `w` 打开任务管理器 |
| 帮助 / 退出 | `~` 或 `F1` / `q` | `Q` 退出且不输出 cwd 文件，`⌃C` 关闭标签 |

### Fish / fzf

| 操作 | 键位 | 说明 |
| --- | --- | --- |
| Ripgrep 实时搜索 | `⌃G` | 调用 `ripgrep_search`，用 ripgrep + fzf 搜索当前目录 |
| 在编辑器中打开匹配 | `⌃O`（fzf 内） | 以 `$EDITOR +行号 文件` 打开，默认 Neovim |
| fzf.fish 目录 / Git 历史 | `⌃⌥F` / `⌃⌥L` | 默认绑定，同时覆盖 default 与 insert 模式 |
| fzf.fish Git 状态 / 进程 | `⌃⌥S` / `⌃⌥P` | 默认绑定 |
| fzf.fish 历史 / 变量 | `⌃R` / `⌃V` | 默认绑定 |

`⌃G` 定义在 `fish/config.fish` 的 `fish_user_key_bindings` 中；`⌃⌥L` 与 `⌃F` 已不再被 Ghostty 拦截。

#### Fish 缩写与函数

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

函数：

| 命令 | 功能 |
| --- | --- |
| `y` | 打开 Yazi，退出后切换到其中选定的目录 |
| `u` | 统一更新全局工具、应用、tmux 与 Yazi 插件，并执行清理 |
| `proxy` | 开启终端代理环境变量（大小写 `http_proxy`/`https_proxy`/`all_proxy` 全设 + `NO_PROXY` 排除本机；`-q` 静默不打印；7890 没监听会先提示） |
| `unproxy` | 关闭当前终端的代理（清掉 `proxy` 设的所有大小写变量，不影响 mihomo 后台进程） |
| `px` | 切换终端代理环境变量（未开启则调用 `proxy`，已开启则调用 `unproxy`） |
| `quota` | 查看 magpie 各 provider 的额度概览；`quota check` 忽略缓存重新查一次，只在超阈值时打印警告 |
| `usage` | 查看 magpie 用量统计（tokens / 花费 / 模型 / agent / 每日趋势），可带 `today`、`7d`、`30d`、`all`、`--days N`、`--last 24h` |

### btop

`btop.conf` 开启 `vim_keys = true`，与 Vim / Yazi 的 `h/j/k/l` 保持一致。

| 操作 | 键位 | 说明 |
| --- | --- | --- |
| 列表导航 | `h/j/k/l`（或方向键） | 左 / 下 / 上 / 右 |
| 首尾跳转 | `g` / `G` | 顶部 / 底部 |
| 帮助 / 结束进程 | `H` / `K` | 需按住 Shift，因为 `h` / `k` 在 `vim_keys` 下用于导航 |
| 主菜单 / 切换预设 | `m` / `p` | — |
| 退出 | `q` | — |

> 说明：本仓库只管理上述终端与命令行应用的配置；通过 `Brewfile` 安装的 GUI 应用快捷键以及 macOS 系统级快捷键不在仓库内。

## 🔔 额度提醒

`scripts/quota-check.sh` 读取 `magpie quota --json`，在某个额度告急时往终端（stderr）打印一段警告，没有超阈值就什么都不输出。`fish/config.fish` 在交互式启动时调用 `quota_warn`，所以每次开新 shell 都会检查一次——不发系统通知、不装 launchd 任务。

为了不拖慢开 shell，结果会缓存到 `~/.cache/magpie-quota/last`（首行是时间戳，其后是 `magpie quota --json` 的原始输出），`QUOTA_MAX_AGE_MIN`（默认 30）分钟内直接复用、不打网络，过期才重新查询。缓存存的是原始数据、渲染每次重做，所以命中缓存时外观与实时查询完全一致。

判定规则：

- 订阅窗口（`5 hours` / `7 days` / `Month` 等）已用百分比 ≥ `QUOTA_WARN_PERCENT`（默认 80）。
- 按量余额低于 `QUOTA_MIN_BALANCE`（默认 20）。
- 套餐外的额外用量（如 kimi 的 `Extra usage`）只展示、不警告——余额为 0 是常态，每次开 shell 都提一遍只是噪音。
- 读不到上游、只有 magpie 本地缓存时，输出里会标注「缓存，数据可能过期」。
- 查询失败（找不到 magpie / jq、输出不是合法 JSON）时静默退出，不打扰开 shell；只有 `--status` 会把原因打印出来。

常用命令：

```sh
quota                                 # 额度概览（始终重新查询）
quota check                           # 忽略缓存重新查一次，只在超阈值时打印警告
usage                                 # 近 30 天用量统计（见下一节）
bash scripts/quota-check.sh           # 默认模式：走缓存，超阈值才打印警告
bash scripts/quota-check.sh --status  # 概览
bash scripts/quota-check.sh --fresh   # 忽略缓存重新查一次
bash scripts/quota-check.sh --status --no-color  # 强制无色（管道里默认就是无色）
```

开 shell 时的告警长这样（进度条、颜色与概览一致，超阈值项标 ⚠）：

```
⚠ magpie 额度告急 （阈值：窗口 ≥80% · 余额 <20）
  Kimi Code: Month     ▰▰▰▰▰▰▰▰▱▱   81%  剩  19%  01-09 08:00 重置（12 天后） ⚠
  quota 看全部 · quota check 重查
```

`quota` 的概览按 provider 分组，窗口用 10 格刻度条表示已用比例（每格 10%），超阈值的行名称与百分比标红并带 ⚠，重置时间后的括号里是相对时间，末尾附一段近 30 天用量小节。

进度条是**刻度条**：每格 10%，用斜的粗格表示——已用格 `▰` 沿位置从绿经黄到红渐变（越靠右越红），空槽 `▱` 是暗灰空心格。格子比行高矮，相邻两行不会贴在一起；无色时同样靠形状区分（`▰` 已用、`▱` 空槽）：

```
magpie 额度概览 （警告阈值：窗口 ≥80% · 余额 <20）
────────────────────────────────────────────────────────────
Kimi Code
  5 hours      ▱▱▱▱▱▱▱▱▱▱    0%  剩 100%  12-27 18:40 重置（2 小时 45 分后）
  Month        ▰▰▰▰▰▰▰▰▱▱   81%  剩  19%  01-09 08:00 重置（12 天后）  ⚠
  Extra usage  余额 0 CNY

MiniMax (China)
  5 hours      ▱▱▱▱▱▱▱▱▱▱    0%  剩 100%  12-27 20:18 重置（4 小时 56 分后）
  7 days       ▰▰▰▱▱▱▱▱▱▱   28%  剩  72%  01-02 20:59 重置（6 天后）

DeepSeek
  余额         ¥66.44

1 项超阈值 ⚠ · 3 个 provider

用量 · 近 30 天   1.1M tokens · 308 次 · ≈$2.65 · 缓存命中 97%
  minimax-cn/minimax-m4     ▰▰▰▰▰▰▰▰▰▰   98%  $2.61
  deepseek/deepseek-flash   ▰▱▱▱▱▱▱▱▱▱    1%  $0.034
  kimi/k3.2-flash           ▰▱▱▱▱▱▱▱▱▱    0%  $0.0068
  opencode/gpt-5            ▰▱▱▱▱▱▱▱▱▱    0%  $0.0003
```

这段小节会**列出窗口内所有用到的模型**（按花费降序），不再把尾部折叠成「其余 N 个模型」。

颜色只在 stdout 是终端时输出；`--no-color` 或环境变量 `NO_COLOR` 可关闭。

阈值与缓存有效期都可用环境变量覆盖，例如 `QUOTA_WARN_PERCENT=90 QUOTA_MIN_BALANCE=50 quota check`；想长期生效就写进 `~/.config/fish/conf.d/local.fish`（该目录不入库）。

不想在开 shell 时看到提示，注释掉 `fish/config.fish` 里的 `quota_warn` 一行即可；想要菜单栏常驻显示额度，另行执行 `magpie autostart on`。

## 📊 用量统计

`scripts/usage.sh` 把 `magpie usage --csv`（读本地用量日志，不打网络）聚合成带占比条与颜色的表格。`usage` 是它的 Fish 包装，参数与 `magpie usage` 的窗口一致：

```sh
usage                # 近 30 天（默认）
usage today          # 今天
usage 7d             # 近 7 天
usage all            # 全部
usage --days 3       # 近 3 天
usage --last 24h     # 最近 24 小时
usage --compact      # 精简小节（总计 + 全部模型；quota 概览末尾那段就是它）
usage --no-color     # 强制无色
```

输出包含：总计（tokens、调用数、花费、失败数、缓存命中率）、按花费降序的模型与 agent（占比条 + 花费 + tokens + 调用数），以及每日花费趋势（数据跨多天时才有）：

```
magpie 用量 · 近 30 天
────────────────────────────────────────────────────────────
1.1M tokens · 305 次调用 · ≈$2.59 · 3 次失败
  in 808K · out 294K · cache read 23.8M · reasoning 184K · 缓存命中 97%

模型（按花费）
  minimax-cn/minimax-m4     ▰▰▰▰▰▰▰▰▰▰   98%     $2.55    924K   287 次
  deepseek/deepseek-flash   ▰▱▱▱▱▱▱▱▱▱    1%    $0.034    169K    11 次
  kimi/k3.2-flash           ▰▱▱▱▱▱▱▱▱▱    0%   $0.0068    8.2K     4 次

Agent（按花费）
  codex                ▰▰▰▰▰▰▰▰▰▰   99%     $2.56    1.1M   279 次
  Kaku                 ▰▱▱▱▱▱▱▱▱▱    1%    $0.029   28.4K    21 次

每日花费（近 14 天）
  ▁▂▃▁▁▂▅▇▃▂▁▁▂▃  12-14 → 12-27   最高 $0.95（12-26）
```

口径：tokens = input + output（与 `magpie usage` 的标题数字一致），花费是 `cost_usd` 求和，模型按 `provider/served_model` 聚合，缓存命中率 = cache read ÷ (cache read + input)。名称列宽随内容伸缩（20–44）；占比条同样是每格 10% 的斜粗格——已用格 `▰` 青→蓝渐变、空槽 `▱` 暗灰，无色时同样靠形状区分；表格内各行紧凑排列，只在分节（模型 / Agent / 每日）之间留空行；颜色只在终端输出，`--no-color` 或 `NO_COLOR` 可关闭。

### `session-unknown` 是什么

用量里偶尔会出现一行 `session-unknown/xxx`。它**不是真的 provider**：magpie 会去读各 agent 的本地会话历史（`magpie sessions read on opencode`），这些调用没走 magpie 网关、记不到真实供应商，magpie 就统一打成 `session-unknown`（二进制里叫 `UnknownProvider`，注释是 "groups local session calls without claiming a supplier"）。

要清掉这类记录，删掉对应的 opencode 会话即可（备份后删除，聊天记录会一起没）：

```sh
bash scripts/purge-opencode-sessions.sh            # 预览，将删哪些会话
bash scripts/purge-opencode-sessions.sh --delete    # 备份后删除
```

不想丢聊天记录、只想让统计里不再出现这一类，就让 magpie 别再读 opencode 的会话历史：

```sh
magpie sessions read off opencode
```

## 🌐 终端代理

`mihomo/` 是 mihomo（Clash Meta 内核）的基础配置，`~/.config/mihomo` 整目录软链到仓库。规则是**国内直连 + 其余兜底走代理**：`GEOSITE,cn` / `GEOIP,cn` 走 `DIRECT`，`MATCH,PROXY` 兜底；`PROXY` 是 `select` 分组，节点全部来自 `proxies.yaml`。端口 `mixed-port: 7890`，与 fish 的 `proxy` / `px` / `unproxy` 对应。

**端口只有一个真相源**：`mihomo/mihomo.env` 里的 `MIHOMO_PORT=7890`。fish 的 `config.fish` 读它并导出 `MIHOMO_PORT`，`proxy` / `px` / `unproxy` / `mh` 和 `scripts/mihomo-*.sh` 都按这个变量拼地址；`ssh/config` 的 `ProxyCommand` 写的是 `${MIHOMO_PORT:-7890}`，跟着环境走。改端口时改 `mihomo.env`，再同步 `mihomo/config.yaml` 的 `mixed-port` 和 `git/config` 的 `http.proxy`（这两处格式不支持变量），最后跑 `bash scripts/ci-check.sh`——里面的「端口口径一致」检查会比对四处，没漏改才会过。

节点文件 `proxies.yaml` 不入库（含节点凭证）。`scripts/mihomo-setup.sh`（`restore.sh` 会调用它，也可以单独跑）的逻辑是：已有 `proxies.yaml` 就直接用，没有就从 Keychain 取订阅链接生成。订阅链接只存本机钥匙串，不进仓库：

```sh
security delete-generic-password -s mihomo-sub -a "$USER"                     # 先删旧条目（-U 不可靠）
security add-generic-password -s mihomo-sub -a "$USER" -w '<订阅链接>' -T /usr/bin/security   # 一次性存入
security find-generic-password -s mihomo-sub -a "$USER" -w                    # 验证：应当打出订阅链接
bash scripts/mihomo-setup.sh                                                  # 生成 proxies.yaml + 装/刷新自启
```

`-w` 的两种正确写法（macOS `security` 的坑）：

- `-w '<订阅链接>'`：直接给值，最稳。
- `-w` 放在**整条命令的最后**（`-T /usr/bin/security -w`）：会提示 `password data for new item:` 并要求再输一遍确认。

别踩这两个坑：`-w` 后面紧跟 `-T ...` 会把 `-T` 当成密码存进去（`find-generic-password -w` 读出来就是 `-T`）；完全省略 `-w` 不会提示，而是静默存一个**空密码**。

手动生成也行：`python3 scripts/sub2clash.py -o ~/.config/mihomo/proxies.yaml '<订阅链接>'`。

校验与运行（手动前台跑；`brew services start mihomo` 用的是 Homebrew 自带的那份配置，不是这份）：

```sh
mihomo -t -f ~/.config/mihomo/config.yaml                    # 只校验配置
mihomo -d ~/.config/mihomo -f ~/.config/mihomo/config.yaml   # 前台运行
```

Fish 里有快捷命令：`mh` 前台启动（7890 被别的程序占用会先提示），`mht` 只校验配置；额外参数会透传给 `mihomo`，例如 `mh -v`。`mhs` 跑 `scripts/mihomo-selftest.sh` 链路自检，参数同样透传，例如 `mhs --restart`。`mhb` 跑 `scripts/mihomo-bench.sh` 实测各节点到 GitHub 的下载速度（见下）。

**选节点：`AUTO` 组 vs `mhb` 实测**。`config.yaml` 里除了 `PROXY`（规则引用的组）还有 `AUTO`：`url-test` 按延迟挑最快的存活节点，用 gstatic 的 204 空响应探测，**不消耗流量包**。`PROXY` 默认指向 `AUTO`，也能在面板里手动钉某个节点。

`AUTO` 有三类节点被 `exclude-filter` 排掉，都是实测踩出来的坑：

- `下载专用 | x0.01`：TLS 握手直接失败（`curl: (35) TLS connect error`），HTTPS 全挂——名字骗人，别用。
- `免费-*`：延迟测不出来（history 为空），稳定性差。
- `x2` / `x1.5`：流量倍率高于 1 倍，GitHub 下载量大时不划算；`x0.8` 的反而留着。

但**延迟 ≠ 带宽**：实测延迟最低的节点未必下载最快，而且节点带宽本身波动很大（同一节点不同轮次能差 4 倍）。所以要"此刻最快的 GitHub 下载"就实测：

```sh
mhb              # 测港/日/新主力节点（约 20 个），测完切到最快的
mhb --all        # 测所有存活节点
mhb --keep       # 只测不切
mhb --auto       # 测完切回 AUTO 组
```

测速文件默认取 GitHub 上的 1.2 MB 文件（`three.js` 的固定 tag 版本），因为测的必须是"到 GitHub 的实际速度"——用第三方测速站的话瓶颈在对方，测出来的排序和 GitHub 对不上。每个节点下一份，候选集约 25 MB，`--all` 约 45 MB。

**查流量**：`mhq` 读订阅链接的 `subscription-userinfo` 头（只发一个 HEAD 请求，不下载订阅内容，链接从钥匙串取、绝不打印明文），显示已用 / 总量 / 剩余 / 到期时间和日均可用额度：

```sh
mhq              # 流量包用量
mhq --raw       # 只打原始的 subscription-userinfo 行
mhq --json      # 输出 JSON，给脚本消费
```

`scripts/mihomo-setup.sh` 会装一个 LaunchAgent（`~/Library/LaunchAgents/local.mihomo.plist`，`RunAtLoad` + `KeepAlive`）：开机自动用仓库这份配置起 mihomo，进程崩了会自动重启；日志在 `~/.config/mihomo/mihomo.log`（不入库）。手动控制：

```sh
launchctl kickstart -k "gui/$(id -u)/local.mihomo"                          # 重启
launchctl bootout "gui/$(id -u)/local.mihomo"                               # 停掉（重启后仍会自启）
launchctl bootstrap "gui/$(id -u)" ~/Library/LaunchAgents/local.mihomo.plist  # 重新加载
```

自启后 7890 一直被占着，`mh` 会提示端口被占用——想手动前台跑就先 `bootout`。端口被别的程序占着时，agent 的 mihomo 会启动但绑不上端口（日志里是 `address already in use`），而且不会自己退出。

控制 API 只监听本机 `127.0.0.1:9090`，网页面板（MetaCubeXD）解压在 `~/.config/mihomo/ui`（不入库）：浏览器打开 <http://127.0.0.1:9090/ui/> 就能像软件一样切节点、看连接、测延迟；首次进入若提示填后端地址，填 `http://127.0.0.1:9090`。面板重装：

```sh
mkdir -p ~/.config/mihomo/ui
curl -L https://github.com/MetaCubeX/metacubexd/releases/latest/download/compressed-dist.tgz | tar xz -C ~/.config/mihomo/ui
```

不想开浏览器时直接用 API：

```sh
curl -s http://127.0.0.1:9090/proxies/PROXY | jq '{now, nodes: (.all | length)}'   # 当前节点
curl -X PUT -H 'Content-Type: application/json' -d '{"name":"香港Y01"}' \
  http://127.0.0.1:9090/proxies/PROXY                                           # 切节点
curl -X PATCH -H 'Content-Type: application/json' -d '{"mode":"global"}' \
  http://127.0.0.1:9090/configs                                                  # rule / global / direct
curl -s http://127.0.0.1:9090/connections | jq '.connections | length'            # 当前连接数
curl -s "http://127.0.0.1:9090/proxies/PROXY/delay?url=http%3A%2F%2Fwww.gstatic.com%2Fgenerate_204&timeout=5000"  # 延迟
```

想要真正的桌面客户端（自带内核 + 界面 + 订阅管理），Homebrew 里有 `clash-verge-rev`、`clash-party`、`clash-mi`、`pluralplay-flclashx`；但它们自己管配置和端口，和仓库这份 `config.yaml` 是两套。

首次运行会联网下载 GeoIP / GeoSite 数据。7890 被别的代理客户端占用时 mihomo 起不来，先退出它，或改 `mixed-port` 并同步改 `fish/functions/proxy.fish`。

**mihomo 后台自启 ≠ 终端自动走代理**：LaunchAgent 只把代理服务跑在 `127.0.0.1:7890` 上（没开 TUN），终端命令靠 `http_proxy` 等环境变量找到它。现在 `fish/config.fish` 在交互式 shell 启动时会检测 7890 是否有进程监听，有就自动执行 `proxy -q`（不打印横幅）：

- 新开的交互式 fish 默认就挂着代理；不需要时敲 `unproxy` 只关当前这个终端（`proxy` / `px` 可再打开）。
- 大小写变量都会设（`curl` 只认小写 `http_proxy`、不认大写 `HTTP_PROXY`），同时设 `NO_PROXY=localhost,127.0.0.1,::1` 让本机服务直连。
- 想让这台机器新开终端都不自动挂：在 fish 里执行 `set -U fish_auto_proxy 0`；恢复用 `set -U fish_auto_proxy 1`。
- 非交互 shell（`fish -c ...` 脚本）不会自动挂，避免污染脚本环境。

### Git / SSH 也要显式走代理

`http_proxy` 这类环境变量只对 **HTTP(S) 协议**生效。`git clone git@github.com:xxx` 走的是 SSH 协议，Git 和 OpenSSH 都不会读这些变量——SSH 也不读 `http.proxy` 配置。没配代理时 SSH 是裸奔直连 GitHub，实测被限速到 **60 KiB/s**，还会在传输中途被掐断（`fetch-pack: unexpected disconnect`）；走 mihomo 后同仓库实测 **3.2 MiB/s**，7.8 MiB 用了 10 秒。

两处都要配，缺一不可：

- **SSH（`git@github.com:`）** → `~/.ssh/config` 的 `ProxyCommand`：`nc -X 5 -x 127.0.0.1:7890 %h %p`（macOS 自带 nc 支持 `-X 5` socks5 与 `-x`）。
- **HTTPS（`https://github.com/`）** → `git/config` 的 `http.proxy = http://127.0.0.1:7890`，由 Git 的 libcurl 读取。

`~/.ssh/config` 本身**归 dotfiles 管**：它是软链，指向仓库里的 `ssh/config` 模板（`scripts/restore.sh` 负责链接，密钥本身不入库）。所以换机器跑一遍 `restore.sh` 就有这条 `ProxyCommand`，不用再手敲；`scripts/setup.sh` 发现它是软链时会跳过写入，要改就去改仓库里的 `ssh/config`。

那条 `ProxyCommand` 写成 `sh -c 'nc -X 5 -x 127.0.0.1:${MIHOMO_PORT:-7890} %h %p 2>/dev/null || nc %h %p'`：端口跟着 `MIHOMO_PORT` 走（见上面的「端口只有一个真相源」），第一个 `nc` 连不通代理时回落到直连，mihomo 没起来也不会彻底连不上 GitHub。

链路自检：`scripts/mihomo-selftest.sh` 把「钥匙串订阅 → `proxies.yaml` → `mihomo -t` → LaunchAgent → 控制器/面板 → 真实分流」整条链路跑一遍，逐项输出 `[✓]/[✗]` 并以非零码退出。默认只读，不改任何文件：

```sh
bash scripts/mihomo-selftest.sh            # 只读检查
bash scripts/mihomo-selftest.sh --offline  # 跳过联网项（订阅拉取、真实代理请求）
bash scripts/mihomo-selftest.sh --restart  # 额外验证 KeepAlive：kill -9 后应自动拉起
```

覆盖的检查项：钥匙串里有非空且形如 http(s) 的订阅链接（只打印 host 与长度，不打印明文）、订阅可拉取且能转出节点、`proxies.yaml` 存在/非空/权限 600、节点名与当前订阅是否一致、`mihomo -t` 校验、plist 的 `RunAtLoad`+`KeepAlive` 与运行状态、`/version` 与 `PROXY` 分组节点数（会和 `proxies.yaml` 对账）、provider 存活数、面板 `/ui/`、国内直连（出口应为国内 IP）与境外兜底（HTTP 200）、代理出口 IP。环境变量 `MIHOMO_CONFIG_DIR` / `MIHOMO_SUB_SERVICE` / `MIHOMO_AGENT_LABEL` / `MIHOMO_SKIP_AGENT` / `MIHOMO_API` / `MIHOMO_PROXY` 与 `mihomo-setup.sh` 保持一致，方便在隔离目录里测。

## 🔄 更新与维护

`u` 会就地更新以下内容，某一项失败会继续执行其余独立步骤，并累计失败次数：

- Homebrew：`brew update` / `upgrade` / `upgrade --cask --greedy` / `autoremove` / `cleanup --prune=all`（不再自动重写 `Brewfile`）。
- Neovim：`Lazy! sync`、`AstroUpdate`、`MasonToolsUpdate`、`TSUpdateSync`。
- Go：遍历 `GOPATH/bin` 中的可执行文件，重新 `go install <pkg>@latest`。
- Node：`npm update -g`、`npm cache clean --force`、`pnpm update -g`、`pnpm store prune`。
- Python：`uv tool upgrade --all`。
- Fisher：`fisher update`。
- tmux：逐个插件执行 `git pull --ff-only` 与子模块更新。
- Yazi：`ya pkg upgrade`，失败最多重试 3 次。
- Mole：`mo clean` 与 `mo purge`。

结尾会输出 `✓ All updated` 或 `✗ Update finished with N failure(s)`，以失败计数汇总结果（函数本身不会返回非零退出码）。`u` 不会拉取本仓库，配置同步需自行执行 Git 操作。

## ✅ 本地校验

CI 与本地共用同一套脚本，提交前跑一下即可复现流水线。

`bash scripts/ci-check.sh`（静态检查 + 一致性检查）：

- 静态检查：被跟踪的 shell 脚本 `bash -n`、`shellcheck` 的 error 级、`Brewfile` 的 `ruby -c`、fish 文件 `fish -n`。
- 一致性检查：部署清单 ↔ 仓库实物 ↔ README 逐项一致、被忽略的文件未被重新跟踪、`Brewfile` 的 tap 无死条目且都带 `trusted: true`。
- 仅报告、不阻断的项：`.gitignore` 中的死规则与失效软链接。

`bash scripts/check-brewfile.sh` 会校验 Brewfile 中所有 formula / cask 能否被 Homebrew 解析、来源是否为官方源或 Brewfile 里声明过的 tap、是否有 arm64 bottle / 下载地址；加 `--fetch` 会额外执行 `brew fetch` 把所有 bottle 和 cask 安装包下载到缓存（不安装）来验证资源真实可下载，适合换机前检查网络与镜像是否可用。

CI 在 GitHub 托管的 arm64 macOS runner 上执行 `scripts/ci-check.sh` 与 `scripts/check-brewfile.sh`（仅元数据校验，不下载），触发时机是 push 到 `main`、PR 与手动触发。

**不覆盖范围**：不真的执行 `scripts/setup.sh` 的 SSH、Homebrew 与软件安装流程，不做真实的端到端安装验证。

**提交前自测**：改了 `restore.sh` 的清单或 `Brewfile` 之后，先跑 `bash scripts/ci-check.sh` 和 `bash scripts/check-brewfile.sh`。

## 💡 设计取舍

**仓库只放手写配置。** 由包管理器分发的插件、flavor 与补全（见上方 `.gitignore` 说明）不入库，交给 Fisher / TPM / `ya pkg` / lazy.nvim 各自恢复。仓库因此保持小而可读，代价是首次部署多几步。

**一个工具一个目录，一个软链接。** 目录名与 `~/.config` 下的名字一一对应，不写映射表、不做条件分支，新增工具只是往 `restore.sh` 的清单里加一个名字。

**`u` 失败不中断。** 每个步骤独立执行、分别计数，最后统一汇总 `✓` / `✗`，避免某一步网络超时就让整轮更新白跑。

**`Brewfile` 由手工维护。** `u` 不再自动生成它，新增或移除依赖需要手动编辑。formula 与 cask 主要来自官方 `homebrew/core` 与 `homebrew/cask`；第三方 tap 目前只有一个：`qeude/tap`（提供 `defi` 窗口管理器 cask），已按约定在 Brewfile 中给 tap 加 `trusted: true`（也可以手动 `brew trust --tap/--cask/--formula <name>`），`restore.sh` 在 Homebrew 7+ 上也会自动对 Brewfile 中声明的 tap 执行 `brew trust --tap`。以后新增非官方 tap 时照此办理。

**配置按功能分组。** 文件内标题沿用 `# ── 类别 ──` 的注释样式（见 `fish/config.fish`、`fish/functions/u.fish`）。

**Kaku 与 Ghostty 共存。** Kaku 只替换终端这一层，Fish / Starship / Neovim / tmux / Yazi 全部沿用，因此两套终端可以并存。代价是 Kaku 的 fish 集成是全局的：装上之后 Ghostty 里的 fish 也会多出 `y`（覆盖 `fish/functions/y.fish`）、`k`、`sudo` 包装与 `ll` / `ga` / `gc` 等缩写；AI 的 `#` 拦截只在 Kaku 内生效（在 Ghostty 里实测不会触发）。agent 状态走 OSC 7501，tmux 下必须由程序做 DCS 包装才能穿透（`tmux/tmux.conf` 已开 `allow-passthrough`）。回滚：`kaku reset` 撤集成（保留手写 Lua）+ `brew uninstall --cask kaku`。
