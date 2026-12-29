<div align="center">

# dotfiles

**Apple Silicon macOS 的个人配置仓库**

终端 Ghostty / Kaku · Shell Fish · 编辑器 Neovim · 提示符 Starship · 包管理 Homebrew

[![CI](https://github.com/fluxixix/dotfiles/actions/workflows/ci.yml/badge.svg)](https://github.com/fluxixix/dotfiles/actions/workflows/ci.yml)
[![macOS](https://img.shields.io/badge/macOS-Apple%20Silicon-000000?style=flat-square&logo=apple&logoColor=white)](https://www.apple.com/macos/)

[快速开始](#-快速开始) · [目录结构](#-目录结构) · [命令速查](#-命令速查) · [终端代理](#-终端代理) · [深入文档](docs/deploy.md)

</div>

> 这是 fluxixix 的个人配置，不是通用安装器。想借用请先 fork，并改掉 git 身份（`git/config`）、ssh 配置（`ssh/config`）和 mihomo 订阅；直接部署会把提交身份、密钥文件名和代理设置换成作者的。

## 🚀 快速开始

**新机从零部署**（会依次处理 Xcode CLT、SSH 密钥、Homebrew、Git，克隆仓库后自动部署；CLT 和公钥添加需要手动确认）：

```sh
curl -fsSL https://raw.githubusercontent.com/fluxixix/dotfiles/main/scripts/setup.sh -o /tmp/setup.sh && bash /tmp/setup.sh
```

GitHub 不可直连时走镜像（`GITHUB_PROXY` 默认 `https://ghproxy.net/`，可覆盖）：

```sh
curl -fsSL https://ghproxy.net/https://raw.githubusercontent.com/fluxixix/dotfiles/main/scripts/setup.sh -o /tmp/setup.sh && bash /tmp/setup.sh
```

**已克隆仓库，只部署配置**（需要已装 Homebrew 与 Git）：

```sh
git clone https://github.com/fluxixix/dotfiles.git ~/dotfiles
bash ~/dotfiles/scripts/restore.sh
```

公开仓库用 HTTPS 匿名可读，不用先配 SSH key。SSH 地址只适合作者本人或有写权限的人；普通读者想改请先 fork，再克隆自己的 fork。

部署会改动这些：软链接 15 个配置目录到 `~/.config`、接管 `~/.ssh/config`（原文件先备份）、`brew bundle` 安装 Brewfile 全部软件、生成 mihomo 节点并设开机自启、链接 magpie CLI、恢复 Yazi/Kaku/tmux/Fisher 插件、创建 `secrets.fish` 模板（`600`，API Key 手动填）、把默认 shell 切成 Fish。Kaku 远程访问在配置里默认开启（带官方中继 tunnel，细节见 [docs/deploy.md](docs/deploy.md)），不想开先改 `kaku/kaku.lua`。

想先看会改什么：`bash scripts/restore.sh --dry-run` 只打印软链层差异并跳过包管理器，但仍会创建 `~/.config`、`~/.ssh` 等目录。日常自查用 `doctor`。

手动链接目录（与 `restore.sh` 清单一致，但不等价——不含 ssh、magpie 和插件恢复；目标已存在时 `ln -s` 会失败）：

```fish
mkdir -p ~/.config
for dir in bat btop defi fish ghostty git kaku mihomo npm nvim pip starship tmux uv yazi
    ln -s ~/dotfiles/$dir ~/.config/$dir
end
```

国内镜像与部署细节见 [docs/deploy.md](docs/deploy.md)。

## 📁 目录结构

一个工具一个目录，部署时整目录软链到 `~/.config/<工具>/`：

| 目录 / 文件 | 内容 |
| --- | --- |
| [bat/](bat/) · [btop/](btop/) · [defi/](defi/) | bat 预览、btop 监视、Defi 平铺窗口管理 |
| [fish/](fish/) | `config.fish`、函数、主题、Fisher 插件清单 |
| [ghostty/](ghostty/) · [kaku/](kaku/) | Ghostty 与 Kaku 终端配置（Kaku 其余文件由其托管，不入库） |
| [git/](git/) · [ssh/](ssh/) | git 身份与 Delta；`~/.ssh/config` 模板（含 GitHub `ProxyCommand`） |
| [mihomo/](mihomo/) | mihomo 基础配置；端口真相源 `mihomo.env` |
| [npm/](npm/) · [pip/](pip/) · [uv/](uv/) | 国内镜像配置（npmmirror / 清华 PyPI） |
| [nvim/](nvim/) | AstroNvim v7（lazy.nvim） |
| [starship/](starship/) · [tmux/](tmux/) · [yazi/](yazi/) | 提示符；tmux（前缀 `Ctrl-A`、TPM）；文件管理器 |
| [scripts/](scripts/) | 部署 `setup.sh`/`restore.sh`、诊断 `doctor.sh`、校验 `ci-check.sh`/`test-behavior.sh`/`check-brewfile.sh`、代理与额度脚本；公共函数在 `scripts/lib/common.sh` |
| [Brewfile](Brewfile) · [Brewfile.lock](Brewfile.lock) | Homebrew 依赖清单与本机版本快照 |

插件、主题、补全等由包管理器恢复，不入库（`fish/conf.d/` 里的 `secrets.fish`、`local.fish` 也放这里）。版本钉法见下节，取舍见 [docs/design.md](docs/design.md)。

## 🔗 部署流程

`restore.sh` 顺序：软链配置目录与 `ssh/config` → brew trust + `brew bundle` → mihomo 节点与自启 → magpie CLI → Yazi 插件 → Kaku 集成 → TPM 与 tmux 插件 → `secrets.fish` 模板 → 切换默认 shell → Fisher 插件。关键步骤失败即中止；mihomo、magpie、Yazi、Kaku、Fisher 等可选步骤失败只警告、继续执行，最后看输出确认。需要 sudo 的是写 `/etc/shells` 与 `chsh`；`gh auth login`、Magpie provider、OpenCode / Codex 登录不在仓库里，新机需重新配置。

版本方面说实话：fish/tmux 插件和 Neovim 插件钉了版本（`fish/fish_plugins`、`tmux/tmux.conf`、`nvim/lazy-lock.json`），Homebrew 不支持锁版本，`Brewfile.lock` 只是快照——新机 `brew bundle` 装的是当时最新版，快照的作用是让 CI 和 `doctor` 能发现漂移。细节见 [docs/deploy.md](docs/deploy.md)。

## ⚡ 命令速查

| 命令 | 作用 |
| --- | --- |
| `u` | 更新 Homebrew / Neovim / Go / Node / Python / Fisher / tmux / Yazi，并刷新 `Brewfile.lock` 快照 |
| `y` | 打开 Yazi，退出后切换到选定目录 |
| `proxy` / `unproxy` / `px` | 开关当前终端的代理环境变量 |
| `quota` / `usage` | magpie 额度概览 / 用量统计 |
| `mh` / `mht` / `mhs` / `mhb` / `mhq` | mihomo 前台启动 / 校验 / 自检 / 测速选节点 / 查流量包 |
| `doctor` | 诊断本机与仓库是否对得上 |

`u` 是「升到最新」：Homebrew、Go（`@latest`）、npm 全局包、Neovim 插件都会升，单项失败继续其余步骤并在结尾汇总失败数；它不拉取本仓库。完整键位与函数见 [docs/keys.md](docs/keys.md)。

## 🌐 终端代理

- **端口只有一个真相源**：`mihomo/mihomo.env` 的 `MIHOMO_PORT=7890`。fish 和 `ssh/config` 的 `ProxyCommand` 都运行时现读它，不用改；只有格式不支持变量的 `mihomo/config.yaml`（`mixed-port`）和 `git/config`（`http.proxy`）写了字面量，改端口时同步这两处，`scripts/ci-check.sh` 会比对并禁止字面量外溢。
- **终端自动挂代理**：交互式 fish 启动时检测到端口有监听就执行 `proxy -q`；`unproxy` 只关当前终端。
- **订阅只存钥匙串**：`scripts/mihomo-setup.sh` 生成 `proxies.yaml`（不入库）并安装 LaunchAgent 自启。

架构与常见坑见 [docs/proxy.md](docs/proxy.md)。

## ✅ 本地校验

```sh
bash scripts/ci-check.sh        # 静态检查 + 仓库一致性检查
bash scripts/test-behavior.sh   # 行为测试：配置能不能真的被加载
bash scripts/check-brewfile.sh  # Brewfile 元数据校验（--fetch 会真的下载）
```

CI 在 GitHub 托管的 arm64 macOS runner 上跑这三个脚本（push 到 `main`、PR、手动触发）：会下载校验工具、克隆第三方 tap 并联网查 Brewfile 元数据，但不做真实的端到端安装验证。

## 📚 深入文档

| 文档 | 内容 |
| --- | --- |
| [docs/deploy.md](docs/deploy.md) | 新机部署、国内镜像、配置落地方式 |
| [docs/keys.md](docs/keys.md) | 完整键位表、Fish 缩写与函数速查 |
| [docs/quota.md](docs/quota.md) | magpie 额度提醒、用量统计 |
| [docs/proxy.md](docs/proxy.md) | mihomo 架构、端口、节点、订阅与自检 |
| [docs/design.md](docs/design.md) | 设计取舍与代价 |

<div align="center">
<sub>用 <a href="https://fishshell.com">Fish</a> + <a href="https://starship.cc">Starship</a> + <a href="https://neovim.io">Neovim</a> 驱动</sub>
</div>
