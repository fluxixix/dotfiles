# 终端代理（mihomo）

> 本文是 [dotfiles](../README.md) 的详细文档：mihomo 的架构、端口、节点、订阅与自检。

## 🌐 终端代理

### 架构与端口

`mihomo/` 是 mihomo（Clash Meta 内核）的基础配置，`~/.config/mihomo` 整目录软链到仓库。规则是**国内直连 + 其余兜底走代理**：`GEOSITE,cn` / `GEOIP,cn` 走 `DIRECT`，`MATCH,PROXY` 兜底；`PROXY` 是 `select` 分组，节点全部来自 `proxies.yaml`。

**端口只有一个真相源**：`mihomo/mihomo.env` 里的 `MIHOMO_PORT=7890`。fish 的 `config.fish` 读它并导出 `MIHOMO_PORT`，`proxy` / `px` / `unproxy` / `mh` 和 `scripts/mihomo-*.sh` 都按这个变量拼地址；`ssh/config` 的 `ProxyCommand` 每次连接时现场读 `~/.config/mihomo/mihomo.env` 拿端口，不依赖环境变量、不写字面量。改端口时改 `mihomo.env`，再同步 `mihomo/config.yaml` 的 `mixed-port` 和 `git/config` 的 `http.proxy`（这两处格式不支持变量），最后跑 `bash scripts/ci-check.sh`——里面的「端口口径一致」检查会比对这几处，并禁止端口字面量出现在其他任何地方。

**mihomo 后台自启 ≠ 终端自动走代理**：LaunchAgent 只把代理服务跑在 `127.0.0.1:7890` 上（没开 TUN），终端命令靠 `http_proxy` 等环境变量找到它。`fish/config.fish` 在交互式 shell 启动时会检测端口是否有进程监听，有就自动执行 `proxy -q`（不打印横幅）：

- 新开的交互式 fish 默认就挂着代理；不需要时敲 `unproxy` 只关当前这个终端（`proxy` / `px` 可再打开）。
- 大小写变量都会设（`curl` 只认小写 `http_proxy`、不认大写 `HTTP_PROXY`），同时设 `NO_PROXY=localhost,127.0.0.1,::1` 让本机服务直连。
- 想让这台机器新开终端都不自动挂：在 fish 里执行 `set -U fish_auto_proxy 0`；恢复用 `set -U fish_auto_proxy 1`。
- 非交互 shell（`fish -c ...` 脚本）不会自动挂，避免污染脚本环境。

### 常用命令

| 命令 | 作用 |
| --- | --- |
| `mh` | 前台启动 mihomo（端口被别的程序占用会先提示）；额外参数透传给 `mihomo`，例如 `mh -v` |
| `mht` | 只校验配置（`mihomo -t`） |
| `mhs` | 链路自检（`scripts/mihomo-selftest.sh`），参数透传，例如 `mhs --restart` |
| `mhb` | 实测各节点到 GitHub 的下载速度并切到最快的（`scripts/mihomo-bench.sh`） |
| `mhq` | 查机场流量包用量（`scripts/mihomo-quota.sh`） |

### 选节点

`config.yaml` 里除了 `PROXY`（规则引用的组）还有 `AUTO`：`url-test` 按延迟挑最快的存活节点，用 gstatic 的 204 空响应探测，**不消耗流量包**。`PROXY` 默认指向 `AUTO`，也能在面板里手动钉某个节点。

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

### 查流量

`mhq` 读订阅链接的 `subscription-userinfo` 头（只发一个 HEAD 请求，不下载订阅内容，链接从钥匙串取、绝不打印明文），显示已用 / 总量 / 剩余 / 到期时间和日均可用额度：

```sh
mhq              # 流量包用量
mhq --raw       # 只打原始的 subscription-userinfo 行
mhq --json      # 输出 JSON，给脚本消费
```

### 订阅与自启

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

别踩这两个坑：`-w` 后面紧跟 `-T ...` 会把 `-T` 当成密码存进去（`find-generic-password -w` 读出来就是 `-T`）；完全省略 `-w` 不会提示，而是静默存一个**空密码**。手动生成也行：`python3 scripts/sub2clash.py -o ~/.config/mihomo/proxies.yaml '<订阅链接>'`。

校验与运行（手动前台跑；`brew services start mihomo` 用的是 Homebrew 自带的那份配置，不是这份）：

```sh
mihomo -t -f ~/.config/mihomo/config.yaml                    # 只校验配置
mihomo -d ~/.config/mihomo -f ~/.config/mihomo/config.yaml   # 前台运行
```

`scripts/mihomo-setup.sh` 会装一个 LaunchAgent（`~/Library/LaunchAgents/local.mihomo.plist`，`RunAtLoad` + `KeepAlive`）：开机自动用仓库这份配置起 mihomo，进程崩了会自动重启；日志在 `~/.config/mihomo/mihomo.log`（不入库）。手动控制：

```sh
launchctl kickstart -k "gui/$(id -u)/local.mihomo"                          # 重启
launchctl bootout "gui/$(id -u)/local.mihomo"                               # 停掉（重启后仍会自启）
launchctl bootstrap "gui/$(id -u)" ~/Library/LaunchAgents/local.mihomo.plist  # 重新加载
```

自启后端口一直被占着，`mh` 会提示端口被占用——想手动前台跑就先 `bootout`。端口被别的程序占着时，agent 的 mihomo 会启动但绑不上端口（日志里是 `address already in use`），而且不会自己退出；这时先退出占用它的代理客户端，或按上面的流程改 `mixed-port`（记得同步 `mihomo.env` 与 `git/config`）。首次运行会联网下载 GeoIP / GeoSite 数据。

控制 API 只监听本机 `127.0.0.1:9090`，网页面板（MetaCubeXD）解压在 `~/.config/mihomo/ui`（不入库）：浏览器打开 <http://127.0.0.1:9090/ui/> 就能像软件一样切节点、看连接、测延迟；首次进入若提示填后端地址，填 `http://127.0.0.1:9090`。面板重装：

```sh
mkdir -p ~/.config/mihomo/ui
curl -L https://github.com/MetaCubeX/metacubexd/releases/latest/download/compressed-dist.tgz | tar xz -C ~/.config/mihomo/ui
```

<details>
<summary>不想开浏览器时直接用 API</summary>

```sh
curl -s http://127.0.0.1:9090/proxies/PROXY | jq '{now, nodes: (.all | length)}'   # 当前节点
curl -X PUT -H 'Content-Type: application/json' -d '{"name":"香港Y01"}' \
  http://127.0.0.1:9090/proxies/PROXY                                           # 切节点
curl -X PATCH -H 'Content-Type: application/json' -d '{"mode":"global"}' \
  http://127.0.0.1:9090/configs                                                  # rule / global / direct
curl -s http://127.0.0.1:9090/connections | jq '.connections | length'            # 当前连接数
curl -s "http://127.0.0.1:9090/proxies/PROXY/delay?url=http%3A%2F%2Fwww.gstatic.com%2Fgenerate_204&timeout=5000"  # 延迟
```

</details>

想要真正的桌面客户端（自带内核 + 界面 + 订阅管理），Homebrew 里有 `clash-verge-rev`、`clash-party`、`clash-mi`、`pluralplay-flclashx`；但它们自己管配置和端口，和仓库这份 `config.yaml` 是两套。

### Git / SSH 也要显式走代理

`http_proxy` 这类环境变量只对 **HTTP(S) 协议**生效。`git clone git@github.com:xxx` 走的是 SSH 协议，Git 和 OpenSSH 都不会读这些变量——SSH 也不读 `http.proxy` 配置。没配代理时 SSH 是裸奔直连 GitHub，实测被限速到 **60 KiB/s**，还会在传输中途被掐断（`fetch-pack: unexpected disconnect`）；走 mihomo 后同仓库实测 **3.2 MiB/s**，7.8 MiB 用了 10 秒。

两处都要配，缺一不可：

- **SSH（`git@github.com:`）** → `~/.ssh/config` 的 `ProxyCommand`：`nc -X 5 -x 127.0.0.1:7890 %h %p`（macOS 自带 nc 支持 `-X 5` socks5 与 `-x`）。
- **HTTPS（`https://github.com/`）** → `git/config` 的 `http.proxy = http://127.0.0.1:7890`，由 Git 的 libcurl 读取。

`~/.ssh/config` 本身**归 dotfiles 管**：它是软链，指向仓库里的 `ssh/config` 模板（`scripts/restore.sh` 负责链接，密钥本身不入库）。所以换机器跑一遍 `restore.sh` 就有这条 `ProxyCommand`，不用再手敲；`scripts/setup.sh` 发现它是软链时会跳过写入，要改就去改仓库里的 `ssh/config`。

那条 `ProxyCommand` 写成 `sh -c 'p=$(sed -n "s/^MIHOMO_PORT=\([0-9]\{1,\}\).*/\1/p" "$HOME/.config/mihomo/mihomo.env" 2>/dev/null); if [ -n "$p" ]; then nc -X 5 -x "127.0.0.1:$p" %h %p 2>/dev/null || nc %h %p; else nc %h %p; fi'`：端口从真相源现读，第一个 `nc` 连不通代理时回落到直连，读不到端口（文件不存在）时直接直连，mihomo 没起来也不会彻底连不上 GitHub。

### 自检

`scripts/mihomo-selftest.sh` 把「钥匙串订阅 → `proxies.yaml` → `mihomo -t` → LaunchAgent → 控制器/面板 → 真实分流」整条链路跑一遍，逐项输出 `[✓]/[✗]` 并以非零码退出。默认只读，不改任何文件：

```sh
bash scripts/mihomo-selftest.sh            # 只读检查
bash scripts/mihomo-selftest.sh --offline  # 跳过联网项（订阅拉取、真实代理请求）
bash scripts/mihomo-selftest.sh --restart  # 额外验证 KeepAlive：kill -9 后应自动拉起
```

覆盖的检查项：钥匙串里有非空且形如 http(s) 的订阅链接（只打印 host 与长度，不打印明文）、订阅可拉取且能转出节点、`proxies.yaml` 存在/非空/权限 600、节点名与当前订阅是否一致、`mihomo -t` 校验、plist 的 `RunAtLoad`+`KeepAlive` 与运行状态、`/version` 与 `PROXY` 分组节点数（会和 `proxies.yaml` 对账）、provider 存活数、面板 `/ui/`、国内直连（出口应为国内 IP）与境外兜底（HTTP 200）、代理出口 IP。环境变量 `MIHOMO_CONFIG_DIR` / `MIHOMO_SUB_SERVICE` / `MIHOMO_AGENT_LABEL` / `MIHOMO_SKIP_AGENT` / `MIHOMO_API` / `MIHOMO_PROXY` 与 `mihomo-setup.sh` 保持一致，方便在隔离目录里测。

← 返回 [dotfiles 主页](../README.md)

