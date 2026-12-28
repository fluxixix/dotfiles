# 设计取舍

> 本文是 [dotfiles](../README.md) 的详细文档：这套配置为什么这么设计，以及代价是什么。

## 💡 设计取舍

**仓库只放手写配置。** 由包管理器分发的插件、flavor 与补全（见 README 的[目录结构](../README.md#-目录结构)说明）不入库，交给 Fisher / TPM / `ya pkg` / lazy.nvim 各自恢复。仓库因此保持小而可读，代价是首次部署多几步。

**一个工具一个目录，一个软链接。** 目录名与 `~/.config` 下的名字一一对应，不写映射表、不做条件分支，新增工具只是往 `restore.sh` 的清单里加一个名字。

**`u` 失败不中断。** 每个步骤独立执行、分别计数，最后统一汇总 `✓` / `✗`，避免某一步网络超时就让整轮更新白跑。

**`Brewfile` 由手工维护。** `u` 不再自动生成它，新增或移除依赖需要手动编辑。formula 与 cask 主要来自官方 `homebrew/core` 与 `homebrew/cask`；第三方 tap 目前只有一个：`qeude/tap`（提供 `defi` 窗口管理器 cask），已按约定在 Brewfile 中给 tap 加 `trusted: true`（也可以手动 `brew trust --tap/--cask/--formula <name>`），`restore.sh` 在 Homebrew 7+ 上也会自动对 Brewfile 中声明的 tap 执行 `brew trust --tap`。以后新增非官方 tap 时照此办理。

**配置按功能分组。** 文件内标题沿用 `# ── 类别 ──` 的注释样式（见 `fish/config.fish`、`fish/functions/u.fish`）。

**一个事实只有一个源头。** mihomo 端口只写在 `mihomo/mihomo.env` 一处：fish 读它、脚本读它、`ssh/config` 的 ProxyCommand 运行时读它。只有两处格式不支持变量（`mihomo/config.yaml` 的 `mixed-port`、`git/config` 的 `http.proxy`）不得不写字面量，CI 会比对它们和真相源是否一致，并禁止端口字面量出现在其他任何地方。代价是多了一次「改端口要同步两处」的仪式，但换来的是「改了端口忘了改别处」这种问题在 CI 就红，而不是等到 SSH 连不上才发现。

**依赖钉版本。** `fish/fish_plugins` 用 `owner/repo@ref`、`tmux/tmux.conf` 的 `@plugin` 用 `owner/repo#ref`，没有 release tag 的仓库钉到 commit；`restore.sh` 按清单里的版本安装，`u` 把插件同步回固定版本。Homebrew 不支持锁版本，改用 `Brewfile.lock` 记录本机实际版本，CI 校验它与 Brewfile 条目一致。代价是插件不会自动跟进上游更新——要更新就改清单里那一行，升级动作是显式的、可复现的。

**静态检查与行为测试分开。** `ci-check.sh` 只做「静态对不对」：语法、清单一致、版本钉没钉、端口有没有外溢；`test-behavior.sh` 做「跑起来会不会炸」：fish 配置能不能 source、tmux 配置能不能加载、ssh / git 配置能不能解析、关键文件格式对不对。两者都在隔离的临时 HOME 里跑，不碰本机配置、不联网。

**一份文件一个所有者。** `~/.ssh/config` 归仓库的 `ssh/config` 模板管（`setup.sh` 不再自己写一份），`~/.config/<工具>` 归仓库的对应目录管。被占用的真实文件不会被静默覆盖：软链前先备份成 `.bak.<时间戳>`，或者明确警告并跳过。

**Kaku 与 Ghostty 共存。** Kaku 只替换终端这一层，Fish / Starship / Neovim / tmux / Yazi 全部沿用，因此两套终端可以并存。代价是 Kaku 的 fish 集成是全局的：装上之后 Ghostty 里的 fish 也会多出 `y`（覆盖 `fish/functions/y.fish`）、`k`、`sudo` 包装与 `ll` / `ga` / `gc` 等缩写；AI 的 `#` 拦截只在 Kaku 内生效（在 Ghostty 里实测不会触发）。agent 状态走 OSC 7501，tmux 下必须由程序做 DCS 包装才能穿透（`tmux/tmux.conf` 已开 `allow-passthrough`）。回滚：`kaku reset` 撤集成（保留手写 Lua）+ `brew uninstall --cask kaku`。

← 返回 [dotfiles 主页](../README.md)
