<div align="center">
  <h1>dotfiles</h1>
  <p><b>我的 macOS 配置，一条命令把新机器变成顺手的样子。Apple Silicon，终端、编辑器、代理和日常工具都在里面。</b></p>
  <a href="https://github.com/fluxixix/dotfiles/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/fluxixix/dotfiles/ci.yml?style=flat-square&label=CI" alt="CI"></a>
  <img src="https://img.shields.io/badge/macOS-Apple%20Silicon-black?style=flat-square" alt="macOS Apple Silicon">
</div>

> 这是我自己的配置。想拿去用，先 fork，删掉用不上的，把 git 身份、ssh 配置和 mihomo 订阅换成你自己的再装，不然提交身份和代理都会变成我的。

## 特性

- **一条命令装完**：新机器上跑 setup，Xcode 命令行工具、SSH 密钥、Homebrew、Git 依次装好，克隆仓库后自动部署，GitHub 直连不了也能走镜像
- **终端顺手**：Ghostty 和 Kaku 双终端，Fish + Starship，tmux 分屏，Yazi 管文件，键位尽量贴 Mac 习惯
- **编辑器开箱能用**：Neovim（AstroNvim），插件版本钉在清单里，换机器装出来是同一个样子
- **代理不折腾**：mihomo 端口只写在一个地方，fish、ssh、git 都读它，改端口不用到处找；`proxy` / `unproxy` 开关当前终端
- **国内网络友好**：Homebrew、npm、pip、uv 都配了国内镜像，装东西不用等
- **能自检**：`doctor` 看这台机器和仓库对不对得上，CI 在 arm64 macOS 上跑静态与一致性校验

## 快速上手

新机器从零开始：

```sh
curl -fsSL https://raw.githubusercontent.com/fluxixix/dotfiles/main/scripts/setup.sh -o /tmp/setup.sh && bash /tmp/setup.sh
```

GitHub 直连不了的话，在链接前面加个镜像，比如 `https://ghproxy.net/`。

已经克隆下来了，只想部署配置（前提是 Homebrew 和 Git 已经有了）：

```sh
bash ~/dotfiles/scripts/restore.sh
```

仓库是公开的，HTTPS 直接能读；SSH 克隆是我自己用的，你要改就 fork 自己的那份。部署会把配置目录软链过去、接管 `~/.ssh/config`（原来的先备份）、按 Brewfile 装软件、把默认 shell 换成 Fish。不放心先 `bash scripts/restore.sh --dry-run` 看看它打算干什么，细节在 [docs/deploy.md](docs/deploy.md)。

## 里面有什么

一个工具一个目录，整个目录软链到 `~/.config/` 下面，翻目录就知道有什么：

`fish` `ghostty` `kaku` `nvim` `tmux` `yazi` `starship` `git` `ssh` `mihomo` `bat` `btop` `defi` `npm` `pip` `uv`，再加上 [Brewfile](Brewfile) 和 [scripts/](scripts/) 里的维护脚本。

几个约定：API Key 放在 `~/.config/fish/conf.d/secrets.fish`，不进仓库；Homebrew 装了什么记在 `Brewfile.lock` 快照里。为什么这么搞，写在 [docs/design.md](docs/design.md)。

## 平时用

- `u` — 一键更新：Homebrew、Neovim、Go、Node、Python 和各种插件，顺便刷新版本快照
- `doctor` — 看看这台机器和仓库对不对得上
- `proxy` / `unproxy` — 给当前终端开、关代理

键位和函数在 [docs/keys.md](docs/keys.md)，代理怎么走的在 [docs/proxy.md](docs/proxy.md)，查 AI 额度的在 [docs/quota.md](docs/quota.md)。

## 校验

```sh
bash scripts/ci-check.sh && bash scripts/test-behavior.sh && bash scripts/check-brewfile.sh
```

CI 跑的也是这一套。不过它只查静态的东西和一致性，不会真的装一遍。
