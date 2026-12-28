# 部署细节

> 本文是 [dotfiles](../README.md) 的详细文档：新机部署流程、镜像方案与配置落地方式。

## 🚀 快速开始

前置条件：已装 Homebrew 与 Git。GitHub / Gitee 的 SSH 密钥可由 `scripts/setup.sh` 代生成（首次仍需手动把公钥加到对应网站）。

### 新机第一次：从零执行 setup.sh

`setup.sh` 依次检查 Xcode CLT、配置 GitHub / Gitee SSH、安装 Homebrew（`HOMEBREW_MIRROR=1` 走清华 TUNA 镜像）、安装 Git、克隆 `~/dotfiles`，最后调用 `restore.sh`：

```sh
# GitHub 可直连时
curl -fsSL https://raw.githubusercontent.com/fluxixix/dotfiles/main/scripts/setup.sh -o /tmp/setup.sh && bash /tmp/setup.sh
# 无法直连 GitHub 时走镜像（ghproxy.net，可用 GITHUB_PROXY 覆盖）
curl -fsSL https://ghproxy.net/https://raw.githubusercontent.com/fluxixix/dotfiles/main/scripts/setup.sh -o /tmp/setup.sh && bash /tmp/setup.sh
```

### 已经克隆仓库 / 只想部署配置

建议克隆到 `~/dotfiles`（`scripts/setup.sh` 固定按 `$HOME/dotfiles` 操作）：

```sh
git clone https://github.com/fluxixix/dotfiles.git ~/dotfiles
bash ~/dotfiles/scripts/restore.sh
```

公开仓库用 HTTPS 匿名可读，不用先配 SSH key；已经有 GitHub SSH key 的换成 `git@github.com:fluxixix/dotfiles.git` 更省事，推送也方便。

`restore.sh` 还会把 `ssh/config` 软链到 `~/.ssh/config`。这个文件**只有一个所有者**：仓库里的模板。若目标已存在且不是软链，会先备份成 `~/.ssh/config.bak.<时间戳>` 再接管，不会丢你原来的内容。

想先看看会改动什么再动手，用 `--dry-run`：它只打印软链层的实际差异（哪些已就位、哪些会新建、哪些会改指向、哪些会被备份接管），不动任何文件，也不跑包管理器。

只想手动链接、不跑完整脚本的话，等价的 Fish 写法如下（目录清单与 `restore.sh` 一致）：

```fish
mkdir -p ~/.config
for dir in bat btop defi fish ghostty git kaku mihomo npm nvim pip starship tmux uv yazi
    ln -s ~/dotfiles/$dir ~/.config/$dir
end
```

`restore.sh` 还会链接 `ssh/config` 到 `~/.ssh/config`（见[终端代理](../README.md#-终端代理)）。Homebrew 的 `magpie` Cask 只安装 `/Applications/magpie.app`、不提供命令行入口，`restore.sh` 会在 `brew bundle` 之后把 `/Applications/magpie.app/Contents/MacOS/magpie` 软链到 `~/.local/bin/magpie`（`~/.local/bin` 已在 Fish `PATH` 中），使 `magpie`、`magpie tui` 等命令可直接使用。Yazi 的插件与风味不在仓库内，`restore.sh` 会在 `brew bundle` 之后自动执行 `ya pkg install` 恢复。

敏感变量（如 API Key）放在 `~/.config/fish/conf.d/secrets.fish`（权限 `600`，已被 `.gitignore` 忽略，Fish 自动加载），仓库只保留 `fish/secrets.example.fish` 模板；`restore.sh` 会在该文件不存在时从模板创建并设为 `600`。

### 国内网络 / 镜像

| 场景 | 做法 |
| --- | --- |
| Homebrew 源 | 默认官方源；`HOMEBREW_MIRROR=1` 才启用清华 TUNA（`HOMEBREW_BREW_GIT_REMOTE` / `HOMEBREW_CORE_GIT_REMOTE` / `HOMEBREW_API_DOMAIN` / `HOMEBREW_BOTTLE_DOMAIN`） |
| 临时开启 | `HOMEBREW_MIRROR=1 bash ~/dotfiles/scripts/setup.sh`（新机）或 `HOMEBREW_MIRROR=1 bash ~/dotfiles/scripts/restore.sh`（已克隆） |
| 持久开启 | fish 里 `set -Ux HOMEBREW_MIRROR 1`，或写进 `~/.config/fish/conf.d/local.fish`（与 `secrets.fish` 同目录，不入库） |
| GitHub 不可直连 | `scripts/setup.sh` 自动回退到 `GITHUB_PROXY`（默认 `https://ghproxy.net/`，可覆盖）；克隆 dotfiles、TPM、Fisher、Yazi 包都会走它。镜像克隆后 origin 保持镜像地址（匿名可 pull），要 push 再自行切成 SSH |
| npm / pnpm | npmmirror 镜像与缓存路径（`npm/npmrc`） |
| pip / uv | 清华 PyPI 镜像（`pip/pip.conf`、`uv/uv.toml`） |
| Go | `GOPROXY=https://goproxy.cn,direct`、`GOSUMDB=sum.golang.google.cn`（`fish/config.fish`） |

TUNA 默认关闭，是因为清华 / USTC 的 bottle 清单对刚更新的 formula 有同步延迟，开启后个别 `brew install` 可能报 manifest 找不到。Homebrew Cask（如从 GitHub Releases 下载的 App）和 Neovim 首次启动安装插件仍可能需要代理；`bash scripts/check-brewfile.sh --fetch` 可提前验证下载资源。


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

## 装出来的环境是可复现的

新机 `restore.sh` 之后的环境，和现在这台对得上，靠的是四份「钉子」：

| 依赖 | 版本钉在哪 | 谁负责按它装 |
| --- | --- | --- |
| Fish 插件 | [fish/fish_plugins](../fish/fish_plugins)（`owner/repo@ref`） | `restore.sh` 按钉住的版本装 Fisher，`fisher update` 也认这个 ref |
| tmux 插件 | [tmux/tmux.conf](../tmux/tmux.conf) 的 `@plugin`（`owner/repo#ref`） | `restore.sh` 按它克隆 TPM，`u` 把插件同步回固定版本 |
| Neovim 插件 | [nvim/lazy-lock.json](../nvim/lazy-lock.json) | lazy.nvim 自带 |
| Homebrew | [Brewfile.lock](../Brewfile.lock)（版本快照） | Homebrew 不支持锁版本，用快照记录；`bash scripts/brewfile-lock.sh` 刷新，CI 校验条目与 Brewfile 一致 |

升级某个依赖是显式动作：改清单里那一行，跑 `u`（或 `restore.sh`），提交。这样「环境变了」永远对应一次可回看的 diff，而不是某天突然发现插件行为不一样了。

← 返回 [dotfiles 主页](../README.md)

