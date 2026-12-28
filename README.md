<div align="center">

# dotfiles

**Apple Silicon macOS 的个人配置仓库**

终端 `Ghostty` · Shell `Fish` · 编辑器 `Neovim` · 提示符 `Starship` · 包管理 `Homebrew`

[![macOS](https://img.shields.io/badge/macOS-Apple%20Silicon-000000?style=flat-square&logo=apple&logoColor=white)](https://www.apple.com/macos/)
[![Shell](https://img.shields.io/badge/shell-fish-4aae47?style=flat-square)](https://fishshell.com/)
[![Editor](https://img.shields.io/badge/editor-Neovim-57A143?style=flat-square&logo=neovim&logoColor=white)](https://neovim.io/)
[![Terminal](https://img.shields.io/badge/terminal-Ghostty-3D5A80?style=flat-square&logo=ghostty&logoColor=white)](https://ghostty.org/)
[![Homebrew](https://img.shields.io/badge/packages-Homebrew-FBB040?style=flat-square&logo=homebrew&logoColor=white)](https://brew.sh/)

[🚀 快速开始](#-快速开始) · [📁 目录结构](#-目录结构) · [⚡ 命令速查](#-命令速查) · [🌐 终端代理](#-终端代理) · [📚 深入文档](#-深入文档)

</div>

## 📖 目录

- [快速开始](#-快速开始)
- [目录结构](#-目录结构)
- [部署流程](#-部署流程)
- [命令速查](#-命令速查)
- [终端代理](#-终端代理)
- [更新与维护](#-更新与维护)
- [本地校验](#-本地校验)
- [深入文档](#-深入文档)

## 🚀 快速开始

前置条件：已装 Homebrew 与 Git。GitHub / Gitee 的 SSH 密钥可由 `scripts/setup.sh` 代生成（首次仍需手动把公钥加到对应网站）。

**新机从零部署**：

```sh
curl -fsSL https://raw.githubusercontent.com/fluxixix/dotfiles/main/scripts/setup.sh -o /tmp/setup.sh && bash /tmp/setup.sh
```

GitHub 不可直连时走镜像（`GITHUB_PROXY` 默认 `https://ghproxy.net/`，可覆盖）：

```sh
curl -fsSL https://ghproxy.net/https://raw.githubusercontent.com/fluxixix/dotfiles/main/scripts/setup.sh -o /tmp/setup.sh && bash /tmp/setup.sh
```

**已克隆仓库，只部署配置**：

```sh
git clone https://github.com/fluxixix/dotfiles.git ~/dotfiles
bash ~/dotfiles/scripts/restore.sh
```

公开仓库用 HTTPS 匿名可读，不用先配 SSH key；已经有 GitHub SSH key 的换成 `git@github.com:fluxixix/dotfiles.git` 更省事，推送也方便。

手动链接（目录清单与 `restore.sh` 一致）：

```fish
mkdir -p ~/.config
for dir in bat btop defi fish ghostty git kaku mihomo npm nvim pip starship tmux uv yazi
    ln -s ~/dotfiles/$dir ~/.config/$dir
end
```

`restore.sh` 还会把 `ssh/config` 链到 `~/.ssh/config`、把 `magpie` CLI 链到 `~/.local/bin/magpie`、恢复 Yazi 插件；API Key 放 `~/.config/fish/conf.d/secrets.fish`（`600`，不入库），仓库只留 `fish/secrets.example.fish` 模板。国内镜像与部署细节见 [docs/deploy.md](docs/deploy.md)。

## 📁 目录结构

仓库按「一个工具一个目录」组织，部署时每个目录对应一个软链接，工具直接读 `~/.config/<工具>/`：

| 目录 / 文件 | 内容 |
| --- | --- |
| [bat/](bat/) | bat 预览器（默认 Catppuccin Mocha 主题） |
| [btop/](btop/) | btop 资源监视器（greyscale 主题、`vim_keys`） |
| [defi/](defi/) | Defi 平铺式窗口管理器 |
| [fish/](fish/) | `config.fish`、`functions/`、`themes/`、Fisher 插件清单 |
| [ghostty/](ghostty/) | Ghostty 终端：字体、主题、窗口、键位、剪贴板与自定义着色器 |
| [git/](git/) | git 用户信息、Delta（`mellow-barbet` 主题）、全局忽略；`http.proxy` 指向 mihomo |
| [kaku/](kaku/) | Kaku 终端的 Lua 配置（其余由 Kaku 托管，不入库） |
| [mihomo/](mihomo/) | mihomo 基础配置、`AUTO` url-test 组；端口真相源 `mihomo.env` |
| [npm/](npm/) | npm / pnpm 配置（npmmirror 镜像与缓存路径） |
| [nvim/](nvim/) | 基于 lazy.nvim 的 AstroNvim v7 配置 |
| [pip/](pip/) | pip 配置（清华 PyPI 镜像） |
| [scripts/](scripts/) | 部署（`setup.sh`、`restore.sh`）、校验（`ci-check.sh`、`test-behavior.sh`、`check-brewfile.sh`、`brewfile-lock.sh`）、诊断（`doctor.sh`）、代理（`mihomo-*.sh`、`sub2clash.py`）、magpie 展示（`quota-check.sh`、`usage.sh`）；公共函数在 `scripts/lib/common.sh` |
| [ssh/](ssh/) | `~/.ssh/config` 模板，含 GitHub 的 `ProxyCommand` |
| [starship/](starship/) | Starship 提示符与各模块符号 |
| [tmux/](tmux/) | `tmux.conf`：前缀键 `Ctrl-A`、Catppuccin 状态栏、TPM 插件 |
| [uv/](uv/) | uv 配置（清华 PyPI 镜像） |
| [yazi/](yazi/) | 文件管理器配置与包清单 |
| [Brewfile](Brewfile) | Homebrew Formula 与 Cask 依赖清单 |
| [Brewfile.lock](Brewfile.lock) | 本机 Homebrew 依赖版本快照（`bash scripts/brewfile-lock.sh` 刷新，CI 校验与 Brewfile 一致） |

技术栈：Ghostty / Kaku · Fish + Fisher · Starship · tmux + TPM · AstroNvim · Yazi + bat · fd + ripgrep + fzf（`Ctrl-G` 实时搜索） · git + Delta · Homebrew。

依赖全部钉了版本：fish 与 tmux 插件的版本写在各自的清单里（`fish/fish_plugins`、`tmux/tmux.conf`），Homebrew 的版本记在 `Brewfile.lock` 里，Neovim 插件由 `nvim/lazy-lock.json` 锁住。新机装出来的环境和现在这台是对得上的。

以下内容由包管理器恢复，不入库：`yazi/plugins/`、`yazi/flavors/`、`fish/completions/`、`fish/conf.d/`（`secrets.fish`、`local.fish` 放这里）、`tmux/plugins/` 及部分 Fisher / fzf 生成的函数；`kaku/` 下除 `kaku.lua` 外的全部内容由 `kaku init` 恢复；`scripts/privacy-*.sh` 是 privacy.sexy 的产物。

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

脚本以 `set -Eeuo pipefail` 运行，任一步失败即中止；只有软链接步骤例外——目标已被非软链接的现有文件或目录占用时会警告并跳过。

需要手动完成或授权的环节：

- 写入 `/etc/shells` 与 `chsh` 需要 `sudo` 授权。
- 首次使用需在 GitHub 与 Gitee 添加公钥（`setup.sh` 会生成密钥并复制公钥到剪贴板）。
- `~/.config/fish/conf.d/secrets.fish` 中的 API Key 需要手动填入或从安全备份恢复。
- `gh auth login`、Magpie 的 provider 配置与 OpenCode / Codex 的账号登录不在 dotfiles 里，需要在新机重新配置。
- Kaku 的 AI 助手（`kaku ai`）默认关闭，需要时自行开启；远程访问已在 `kaku/kaku.lua` 开启（只监听 `127.0.0.1:9988`，`tunnel` 默认开），不想默认开启就改回 `false`。
- Homebrew 安装脚本、Cask 下载 GitHub Releases 以及 Neovim 首次安装插件可能需要网络代理。

## ⚡ 命令速查

| 命令 | 作用 |
| --- | --- |
| `u` | 就地更新 Homebrew / Neovim / Go / Node / Python / Fisher / tmux / Yazi |
| `y` | 打开 Yazi，退出后切换到其中选定的目录 |
| `proxy` / `unproxy` / `px` | 开关当前终端的代理环境变量 |
| `quota` / `quota check` | 查看 magpie 额度概览 / 忽略缓存重查 |
| `usage` | 查看 magpie 用量统计（`today`、`7d`、`30d`、`all`） |
| `mh` / `mht` / `mhs` | 前台启动 mihomo / 校验配置 / 链路自检 |
| `mhb` | 实测各节点到 GitHub 的下载速度并切到最快的 |
| `mhq` | 查机场流量包用量 |
| `doctor` | 诊断本机与仓库是否对得上（部署、端口、依赖版本、配置可加载） |
| `yau` / `yaa` / `yad` / `yal` | Yazi 包的升级 / 安装 / 删除 / 列表 |

Ghostty、tmux、Neovim、Yazi、btop 的完整键位表，以及全部 Fish 缩写与函数，见 [docs/keys.md](docs/keys.md)。

想知道「本机跟仓库差在哪」，用 `doctor`（逐项体检）或 `bash scripts/restore.sh --dry-run`（只打印将要做的改动，不动文件）。

## 🌐 终端代理

- **端口只有一个真相源**：`mihomo/mihomo.env` 的 `MIHOMO_PORT=7890`；改端口要同步 `mihomo/config.yaml`、`git/config`、`ssh/config`，`scripts/ci-check.sh` 会比对四处。
- **终端自动挂代理**：交互式 fish 启动时检测到端口有监听就执行 `proxy -q`；`unproxy` 只关当前这个终端。
- **SSH 与 Git 要各自配代理**：`~/.ssh/config` 的 `ProxyCommand` 走 socks5，`git/config` 的 `http.proxy` 走 HTTP——`http_proxy` 这类环境变量对 SSH 协议无效。
- **订阅只存钥匙串**：`scripts/mihomo-setup.sh` 生成 `proxies.yaml`（不入库）并安装 LaunchAgent 自启。
- **测速选节点**：`mhb` 实测下载速度并切到最快的节点（延迟最低 ≠ 下载最快），`AUTO` 组按延迟自动选。

架构、节点、订阅、自检与常见坑，见 [docs/proxy.md](docs/proxy.md)。

## 🔄 更新与维护

`u` 会就地更新以下内容，某一项失败会继续执行其余独立步骤，并累计失败次数：

- Homebrew：`update` / `upgrade` / `upgrade --cask --greedy` / `autoremove` / `cleanup --prune=all`。
- Neovim：`Lazy! sync`、`AstroUpdate`、`MasonToolsUpdate`、`TSUpdateSync`。
- Go：遍历 `GOPATH/bin` 中的可执行文件，重新 `go install <pkg>@latest`。
- Node：`npm update -g`、`npm cache clean --force`、`pnpm update -g`、`pnpm store prune`。
- Python：`uv tool upgrade --all`。
- Fisher / tmux / Yazi：`fisher update`、插件 `git pull --ff-only`、`ya pkg upgrade`。
- Mole：`mo clean` 与 `mo purge`。

结尾会输出 `✓ All updated` 或 `✗ Update finished with N failure(s)`，以失败计数汇总结果。`u` 不会拉取本仓库，配置同步需自行执行 Git 操作。

## ✅ 本地校验

CI 与本地共用同一套脚本，提交前跑一下即可复现流水线：

```sh
bash scripts/ci-check.sh        # 静态检查 + 仓库一致性检查
bash scripts/test-behavior.sh   # 行为测试：配置能不能真的被加载
bash scripts/check-brewfile.sh  # Brewfile 元数据校验（--fetch 会真的下载）
```

`ci-check.sh` 覆盖：被跟踪 shell 脚本的 `bash -n` / `shellcheck`、`Brewfile` 的 `ruby -c`、fish 文件的 `fish -n`；部署清单 ↔ 仓库实物 ↔ README 逐项一致；被忽略的文件未被重新跟踪；Brewfile 的 tap 无死条目且都带 `trusted: true`；mihomo 端口只存在于唯一真相源；依赖清单里的插件都钉了版本；`Brewfile.lock` 与 `Brewfile` 条目一致。

`test-behavior.sh` 在隔离的临时 HOME 里跑：fish 配置能不能 source、tmux 配置能不能加载、ssh / git 配置能不能解析、关键配置文件格式对不对，以及 fish / ssh / env 三条路径读到的端口是不是同一个。

CI 在 GitHub 托管的 arm64 macOS runner 上执行这三个脚本（仅元数据与行为校验，不下载），触发时机是 push 到 `main`、PR 与手动触发；不覆盖真实的端到端安装验证。

本机想自查，跑 `doctor`：它会逐项检查部署、端口、依赖版本漂移与配置可加载，并给出修复命令。

## 📚 深入文档

| 文档 | 内容 |
| --- | --- |
| [docs/deploy.md](docs/deploy.md) | 新机部署流程、国内镜像与配置落地方式 |
| [docs/keys.md](docs/keys.md) | 完整键位表、Fish 缩写与函数速查 |
| [docs/quota.md](docs/quota.md) | magpie 额度提醒、用量统计与 `session-unknown` |
| [docs/proxy.md](docs/proxy.md) | mihomo 架构、端口、节点、订阅与自检 |
| [docs/design.md](docs/design.md) | 设计取舍与代价 |

<div align="center">
<sub>用 <a href="https://fishshell.com">Fish</a> + <a href="https://starship.cc">Starship</a> + <a href="https://neovim.io">Neovim</a> 驱动</sub>
</div>
