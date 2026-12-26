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
- [常用操作](#️-常用操作)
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
for dir in bat btop fish ghostty git npm nvim pip starship tmux uv yazi
    ln -s ~/dotfiles/$dir ~/.config/$dir
end
```

Yazi 的插件与风味不在仓库内，`restore.sh` 会在 `brew bundle` 之后自动执行 `ya pkg install` 恢复。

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
| [bat/](bat/) | bat 主题（`themes/Catppuccin Mocha.tmTheme`）与默认 `--theme` 配置 |
| [btop/](btop/) | btop 资源监视器配置（`btop.conf`，greyscale 主题、`vim_keys`、预设布局） |
| [fish/](fish/) | `config.fish`（环境变量、PATH、缩写、fzf、代理）、`functions/`（`u`、`y`、`proxy`、`unproxy`、`ripgrep_search`）、`secrets.example.fish` 模板与 `themes/`（Rosé Pine 主题）；`fish_plugins` 为 Fisher 插件清单 |
| [ghostty/](ghostty/) | Ghostty 终端配置（字体、主题、窗口、键位、剪贴板）与 `shaders/` 自定义光标着色器 |
| [git/](git/) | 用户信息、Delta、同步策略与全局忽略（`config`、`ignore`、`themes.gitconfig`） |
| [npm/](npm/) | npm / pnpm 配置（`npmrc`，npmmirror 镜像与缓存路径） |
| [nvim/](nvim/) | 基于 lazy.nvim 的 AstroNvim v5 配置（`init.lua`、`lua/`、`lazy-lock.json`） |
| [pip/](pip/) | pip 配置（`pip.conf`，清华 PyPI 镜像） |
| [scripts/](scripts/) | 部署与校验脚本（`setup.sh`、`restore.sh`、`ci-check.sh`、`check-brewfile.sh`、rime 更新脚本）；`privacy-*.sh` 由 privacy.sexy 生成，不入库 |
| [starship/](starship/) | Starship 提示符及各模块符号（`starship.toml`） |
| [tmux/](tmux/) | `tmux.conf`（前缀键、TPM 插件）与 `tmux.conf.local` |
| [uv/](uv/) | uv 配置（`uv.toml`，清华 PyPI 镜像） |
| [yazi/](yazi/) | 文件管理器配置（`init.lua`、`keymap.toml`、`theme.toml`、`yazi.toml`、`package.toml`） |
| [Brewfile](Brewfile) | Homebrew Formula 与 Cask 依赖清单 |

`yazi/plugins/`、`yazi/flavors/`、`fish/completions/`、`fish/conf.d/`（本机的 `secrets.fish`、`local.fish` 放这里）、`tmux/plugins/` 及部分 Fisher/fzf 生成的函数已在 `.gitignore` 中排除，需要由对应包管理器恢复；`scripts/privacy-*.sh` 是 privacy.sexy 生成的产物，同样不入库。

## 🧰 技术栈

| 场景 | 选了谁 | 配置位置 |
| --- | --- | --- |
| 终端 | Ghostty（含自定义光标着色器） | [ghostty/](ghostty/) |
| Shell | Fish + Fisher 插件 | [fish/](fish/) |
| 提示符 | Starship | [starship/](starship/) |
| 多路复用 | tmux（前缀键 `Ctrl-A`）+ TPM | [tmux/](tmux/) |
| 编辑器 | Neovim（AstroNvim v5，lazy.nvim 管理） | [nvim/](nvim/) |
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
    C --> D["软链接 12 个配置目录到 ~/.config"]
    D --> E["brew trust + brew bundle --file=~/dotfiles/Brewfile"]
    E --> F["ya pkg install 恢复 Yazi 插件"]
    F --> G["克隆 TPM 并 install_plugins"]
    G --> H["创建 secrets.fish 模板（600）"]
    H --> I["写入 /etc/shells 并 chsh 切换 Fish"]
    I --> J["引导 Fisher 并 fisher update"]
    J --> Z["完成"]
    style A fill:#4aae47,color:#fff
    style Z fill:#3d5a80,color:#fff
```

脚本以 `set -Eeuo pipefail` 运行，任一步失败即中止；只有软链接步骤例外——目标已被非软链接的现有文件或目录占用时会警告并跳过，继续执行后续步骤。

需要手动完成或授权的环节：

- 写入 `/etc/shells` 与 `chsh` 需要 `sudo` 授权。
- 首次使用需在 GitHub 与 Gitee 添加公钥（`setup.sh` 会生成密钥并复制公钥到剪贴板）。
- `~/.config/fish/conf.d/secrets.fish` 中的 API Key 需要手动填入或从安全备份恢复。
- `gh auth login`、Magpie 的 provider 配置与 OpenCode / Codex 的账号登录不在 dotfiles 里，需要在新机重新配置。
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

## ⌨️ 常用操作

以下缩写定义在 Fish 的 `config.fish` 中：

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
| 函数 `px` | 切换 Clash 代理环境变量（未开启则调用 `proxy`，已开启则调用 `unproxy`；`proxy` / `unproxy` 仍可直接使用） |

函数与按键：

| 命令 / 按键 | 功能 |
| --- | --- |
| `y` | 打开 Yazi，退出后切换到其中选定的目录 |
| `Ctrl-G` | 调用 `ripgrep_search`，用 ripgrep 和 fzf 实时搜索；`Ctrl-O` 在编辑器（`$EDITOR`，默认 nvim）中打开匹配位置 |
| `u` | 统一更新全局工具、应用、tmux 与 Yazi 插件，并执行清理 |

tmux 以前缀键 `Ctrl-A` 为主：`=` / `-` 水平/垂直分屏，`c` 新建窗口，`r` 进入调整大小模式后按 `h/j/k/l` 调整、`q` 或 `Escape` 退出，`R` 重新加载配置。鼠标已启用，窗口与窗格序号从 1 开始。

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

`bash scripts/check-brewfile.sh` 会校验 Brewfile 中所有 formula / cask 能否被 Homebrew 解析、是否来自官方源、是否有 arm64 bottle / 下载地址；加 `--fetch` 会额外执行 `brew fetch` 把所有 bottle 和 cask 安装包下载到缓存（不安装）来验证资源真实可下载，适合换机前检查网络与镜像是否可用。

CI 在 GitHub 托管的 arm64 macOS runner 上执行 `scripts/ci-check.sh` 与 `scripts/check-brewfile.sh`（仅元数据校验，不下载），触发时机是 push 到 `main`、PR 与手动触发。

**不覆盖范围**：不真的执行 `scripts/setup.sh` 的 SSH、Homebrew 与软件安装流程，不做真实的端到端安装验证。

**提交前自测**：改了 `restore.sh` 的清单或 `Brewfile` 之后，先跑 `bash scripts/ci-check.sh` 和 `bash scripts/check-brewfile.sh`。

## 💡 设计取舍

**仓库只放手写配置。** 由包管理器分发的插件、flavor 与补全（见上方 `.gitignore` 说明）不入库，交给 Fisher / TPM / `ya pkg` / lazy.nvim 各自恢复。仓库因此保持小而可读，代价是首次部署多几步。

**一个工具一个目录，一个软链接。** 目录名与 `~/.config` 下的名字一一对应，不写映射表、不做条件分支，新增工具只是往 `restore.sh` 的清单里加一个名字。

**`u` 失败不中断。** 每个步骤独立执行、分别计数，最后统一汇总 `✓` / `✗`，避免某一步网络超时就让整轮更新白跑。

**`Brewfile` 由手工维护。** `u` 不再自动生成它，新增或移除依赖需要手动编辑。当前只使用官方 `homebrew/core` 与 `homebrew/cask`，没有第三方 tap；以后如果新增非官方 tap，需要在 Brewfile 中给 tap 加 `trusted: true`（或手动 `brew trust --tap/--cask/--formula <name>`），`restore.sh` 在 Homebrew 7+ 上也会自动对 Brewfile 中声明的 tap 执行 `brew trust --tap`。

**配置按功能分组。** 文件内标题沿用 `# ── 类别 ──` 的注释样式（见 `fish/config.fish`、`fish/functions/u.fish`）。
