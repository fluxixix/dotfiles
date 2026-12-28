# 额度与用量

> 本文是 [dotfiles](../README.md) 的详细文档：magpie 额度提醒、用量统计与 `session-unknown` 的来历。

## 🔔 额度与用量

### 额度提醒

`scripts/quota-check.sh` 读取 `magpie quota --json`，在某个额度告急时往终端（stderr）打印一段警告，没有超阈值就什么都不输出。`fish/config.fish` 在交互式启动时调用 `quota_warn`，所以每次开新 shell 都会检查一次——不发系统通知、不装 launchd 任务。

为了不拖慢开 shell，结果会缓存到 `~/.cache/magpie-quota/last`（首行是时间戳，其后是 `magpie quota --json` 的原始输出），`QUOTA_MAX_AGE_MIN`（默认 30）分钟内直接复用、不打网络，过期才重新查询。缓存存的是原始数据、渲染每次重做，所以命中缓存时外观与实时查询完全一致。

判定规则：

- 订阅窗口（`5 hours` / `7 days` / `Month` 等）已用百分比 ≥ `QUOTA_WARN_PERCENT`（默认 80）。
- 按量余额低于 `QUOTA_MIN_BALANCE`（默认 20）。
- 套餐外的额外用量（如 kimi 的 `Extra usage`）只展示、不警告——余额为 0 是常态，每次开 shell 都提一遍只是噪音。
- 读不到上游、只有 magpie 本地缓存时，输出里会标注「缓存，数据可能过期」。
- 查询失败（找不到 magpie / jq、输出不是合法 JSON）时静默退出，不打扰开 shell；只有 `--status` 会把原因打印出来。

```sh
quota                                 # 额度概览（始终重新查询）
quota check                           # 忽略缓存重新查一次，只在超阈值时打印警告
bash scripts/quota-check.sh           # 默认模式：走缓存，超阈值才打印警告
bash scripts/quota-check.sh --status  # 概览
bash scripts/quota-check.sh --fresh   # 忽略缓存重新查一次
bash scripts/quota-check.sh --status --no-color  # 强制无色（管道里默认就是无色）
```

<details>
<summary>示例输出：开 shell 时的告警与额度概览</summary>

开 shell 时的告警长这样（进度条、颜色与概览一致，超阈值项标 ⚠）：

```
⚠ magpie 额度告急 （阈值：窗口 ≥80% · 余额 <20）
  Kimi Code: Month     ▰▰▰▰▰▰▰▰▱▱   81%  剩  19%  01-09 08:00 重置（12 天后） ⚠
  quota 看全部 · quota check 重查
```

`quota` 的概览按 provider 分组，窗口用 10 格刻度条表示已用比例（每格 10%），超阈值的行名称与百分比标红并带 ⚠，重置时间后的括号里是相对时间，末尾附一段近 30 天用量小节：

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

</details>

阈值与缓存有效期都可用环境变量覆盖，例如 `QUOTA_WARN_PERCENT=90 QUOTA_MIN_BALANCE=50 quota check`；想长期生效就写进 `~/.config/fish/conf.d/local.fish`（该目录不入库）。不想在开 shell 时看到提示，注释掉 `fish/config.fish` 里的 `quota_warn` 一行即可；想要菜单栏常驻显示额度，另行执行 `magpie autostart on`。

### 用量统计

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

<details>
<summary>示例输出</summary>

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

</details>

口径：tokens = input + output（与 `magpie usage` 的标题数字一致），花费是 `cost_usd` 求和，模型按 `provider/served_model` 聚合，缓存命中率 = cache read ÷ (cache read + input)。名称列宽随内容伸缩（20–44）；占比条是每格 10% 的斜粗格——已用格 `▰` 青→蓝渐变、空槽 `▱` 暗灰，无色时同样靠形状区分；表格内各行紧凑排列，只在分节（模型 / Agent / 每日）之间留空行；颜色只在终端输出，`--no-color` 或 `NO_COLOR` 可关闭。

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

← 返回 [dotfiles 主页](../README.md)

