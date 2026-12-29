# 部署细节

> 本文是 [dotfiles](../README.md) 的详细文档：新机部署流程、镜像方案与配置落地方式。快速开始看 README，这里只补细节。

## 🚀 新机从零：setup.sh 做了什么

`setup.sh` 可独立下载到任意位置运行（不依赖仓库里的 `scripts/lib/common.sh`，在仓库内运行时才复用它）。顺序是：检查 Xcode CLT（没装会触发安装并要求重跑）→ 配置 GitHub / Gitee SSH（生成密钥、复制公钥、打开添加页面等你确认；直连不可用则跳过）→ 安装 Homebrew → 安装 Git → 克隆到 `~/dotfiles` → 调用 `restore.sh`。

注意它写死了作者的邮箱和 Gitee 账号名，fork 后先改 `scripts/setup.sh` 再用。克隆方式按可用性选：SSH 通就用 SSH，否则 HTTPS，再不行走 `GITHUB_PROXY` 镜像；镜像克隆后 origin 保持镜像地址（匿名可 pull），作者本人要 push 再切回 SSH。

已经克隆、只想部署配置的，见 README 快速开始。`restore.sh` 接管 `~/.ssh/config` 时，原文件若不是软链会先备份成 `~/.ssh/config.bak.<时间戳>`；配置目录目标已被真实文件/目录占用则警告跳过，不覆盖。

`--dry-run` 只打印软链层差异（已就位 / 将新建 / 将改指向 / 将备份接管）并跳过包管理器等系统改动；但它仍会创建 `~/.config`、`~/.ssh`、`.hushlogin` 并做一次 GitHub 直连探测，不是完全零副作用。

敏感变量放 `~/.config/fish/conf.d/secrets.fish`（`600`，gitignore 忽略，Fish 自动加载），仓库只有 `fish/secrets.example.fish` 模板，`restore.sh` 不存在时从模板创建。`magpie` Cask 只装 App 不提供命令行入口，`restore.sh` 在 `brew bundle` 后把 App 内二进制软链到 `~/.local/bin/magpie`；Yazi 插件与风味同样在 `brew bundle` 后用 `ya pkg install` 恢复。

### 国内网络 / 镜像

| 场景 | 做法 |
| --- | --- |
| Homebrew 源 | 默认官方源；`HOMEBREW_MIRROR=1` 才启用清华 TUNA |
| 临时开启 | `HOMEBREW_MIRROR=1 bash ~/dotfiles/scripts/setup.sh`（新机）或 `.../restore.sh`（已克隆） |
| 持久开启 | fish 里 `set -Ux HOMEBREW_MIRROR 1`，或写进 `~/.config/fish/conf.d/local.fish` |
| GitHub 不可直连 | 自动回退 `GITHUB_PROXY`（默认 `https://ghproxy.net/`，可覆盖）；克隆 dotfiles、TPM、Fisher 走它 |
| npm / pnpm | npmmirror 镜像与缓存路径（`npm/npmrc`） |
| pip / uv | 清华 PyPI 镜像（`pip/pip.conf`、`uv/uv.toml`） |
| Go | `GOPROXY=https://goproxy.cn,direct`、`GOSUMDB=sum.golang.google.cn`（`fish/config.fish`） |

TUNA 默认关闭，是因为 bottle 清单对刚更新的 formula 有同步延迟，开启后个别 `brew install` 可能报 manifest 找不到。Cask 从 GitHub Releases 下载、Neovim 首次装插件仍可能需要代理；`bash scripts/check-brewfile.sh --fetch` 可提前验证下载资源。

## 🔗 restore.sh 的顺序与失败语义

软链 15 个配置目录与 `ssh/config` → brew trust + `brew bundle` → mihomo 节点与开机自启 → magpie CLI → Yazi 插件 → Kaku 集成 → TPM 与 tmux 插件 → `secrets.fish` 模板 → 写 `/etc/shells` 并 `chsh` 切 Fish → Fisher 插件。

关键步骤（软链、brew bundle、TPM 克隆等）失败即中止；可选步骤（mihomo、magpie、Yazi、Kaku、Fisher、brew trust）失败只警告并继续，结尾的成功提示不代表每一步都成功，留意中间的警告。需要手动的：sudo 授权、GitHub/Gitee 添加公钥、填 `secrets.fish`、`gh auth login` 与各 AI 工具账号登录。

Kaku 远程访问在 `kaku/kaku.lua` 里默认开启（`config.remote = { enabled = true }`）：本机页面监听 `127.0.0.1:9988`，但 `tunnel` 默认为开，外网设备可经官方中继接入（仍需先配对浏览器；`kaku remote devices` 查看、`kaku remote revoke <id>` 撤销、`kaku remote off` 关闭）。不想在新机默认开启，部署前先改成 `false`。`assistant.toml` 含密钥，不入库。监听地址与 tunnel 默认值来自 Kaku 上游，仓库里只写了 `enabled`，上游改默认值时这段描述需同步。

## 📂 配置怎么落到 ~/.config

一个工具一个目录，整目录软链到 `~/.config/<工具>/`，工具直接读软链后的路径。改配置就是改仓库文件，`git status` 立刻可见；`git pull` 后无需重新部署。插件、主题、补全由 Fisher / TPM / ya pkg / lazy.nvim 恢复，不入库。

Kaku 同样整目录软链，但只有 `kaku.lua` 入库：它往同一目录写的 `assistant.toml`、AI 会话与记忆、shell 集成和运行状态都由 `.gitignore` 排除、`kaku init` 重新生成。mihomo 同理，只有 `config.yaml` 与 `mihomo.env` 入库，节点文件不入库。

## 版本钉子与可复现性

| 依赖 | 版本钉在哪 | 谁负责按它装 |
| --- | --- | --- |
| Fish 插件 | [fish/fish_plugins](../fish/fish_plugins)（`owner/repo@ref`） | `restore.sh` 引导 Fisher 后 `fisher update` 按 ref 装 |
| tmux 插件 | [tmux/tmux.conf](../tmux/tmux.conf) 的 `@plugin`（`owner/repo#ref`） | `restore.sh` 按 ref 克隆 TPM 并装插件，`u` 把插件同步回固定版本 |
| Neovim 插件 | [nvim/lazy-lock.json](../nvim/lazy-lock.json) | lazy.nvim 自带 |
| Homebrew | [Brewfile.lock](../Brewfile.lock)（版本快照） | 无人强制：Homebrew 不支持锁版本，`brew bundle` 装最新版，快照只供 CI 校验条目一致、`doctor` 报告漂移 |

所以「可复现」只对插件层成立；Homebrew 层是「可观测漂移」。`u` 会把 Homebrew、Go 工具、npm 全局包、Neovim 插件升到最新并刷新快照，升级后记得提交 `Brewfile.lock` 与 `lazy-lock.json` 的变化。

← 返回 [dotfiles 主页](../README.md)
