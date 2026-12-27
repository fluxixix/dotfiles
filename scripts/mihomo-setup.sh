#!/bin/bash
# mihomo 落地：节点文件 proxies.yaml + LaunchAgent 开机自启。
# 幂等，restore.sh 会调用它，也可以单独跑。
#
# 环境变量（测试 / 自定义用）：
#   MIHOMO_CONFIG_DIR   配置根目录，默认 $HOME/.config
#   MIHOMO_SUB_SERVICE  Keychain service 名，默认 mihomo-sub
#   MIHOMO_AGENT_LABEL  LaunchAgent label，默认 local.mihomo
#   MIHOMO_SKIP_AGENT   =1 时不装 / 不动 LaunchAgent

set -Eeuo pipefail
IFS=$'\n\t'

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

info() { echo -e "${GREEN}[✓]${NC} $*"; }
warn() { echo -e "${YELLOW}[!]${NC} $*" >&2; }
die() {
	echo -e "${RED}[✗]${NC} $*" >&2
	exit 1
}

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
DOTFILES_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
CONFIG_DIR="${MIHOMO_CONFIG_DIR:-$HOME/.config}"
MIHOMO_DIR="$CONFIG_DIR/mihomo"
SUB_SERVICE="${MIHOMO_SUB_SERVICE:-mihomo-sub}"
AGENT_LABEL="${MIHOMO_AGENT_LABEL:-local.mihomo}"
AGENT_PLIST="$HOME/Library/LaunchAgents/$AGENT_LABEL.plist"
AGENT_DOMAIN="gui/$(id -u)"

[[ -f "$MIHOMO_DIR/config.yaml" ]] || die "找不到 $MIHOMO_DIR/config.yaml（先跑 scripts/restore.sh 软链配置）"

# ──────────────────────────────────────────────────
# 节点文件：已有就直接用，没有就从 Keychain 取订阅链接生成
# ──────────────────────────────────────────────────
if [[ -f "$MIHOMO_DIR/proxies.yaml" ]]; then
	info "proxies.yaml 已存在，跳过生成"
else
	SUB_URL="$(security find-generic-password -s "$SUB_SERVICE" -a "$USER" -w 2>/dev/null || echo "")"
	if [[ -z "$SUB_URL" ]]; then
		warn "Keychain 里没有订阅链接（service: ${SUB_SERVICE}），未生成 proxies.yaml"
		warn "存入：security delete-generic-password -s ${SUB_SERVICE} -a \"\$USER\"; security add-generic-password -s ${SUB_SERVICE} -a \"\$USER\" -w '<订阅链接>' -T /usr/bin/security"
		warn "再跑：bash scripts/mihomo-setup.sh"
	else
		if python3 "$DOTFILES_DIR/scripts/sub2clash.py" -o "$MIHOMO_DIR/proxies.yaml" "$SUB_URL"; then
			info "proxies.yaml 已从订阅生成"
		else
			warn "sub2clash.py 失败，手动执行：python3 scripts/sub2clash.py -o $MIHOMO_DIR/proxies.yaml '<订阅链接>'"
		fi
	fi
fi

MIHOMO_BIN="$(command -v mihomo 2>/dev/null || echo "")"
if [[ -n "$MIHOMO_BIN" ]]; then
	if mihomo -t -d "$MIHOMO_DIR" -f "$MIHOMO_DIR/config.yaml" >/dev/null 2>&1; then
		info "配置校验通过"
	else
		warn "配置校验失败：mihomo -t -d ${MIHOMO_DIR} -f ${MIHOMO_DIR}/config.yaml"
	fi
fi

# ──────────────────────────────────────────────────
# LaunchAgent：开机自启 + 崩溃自动重启
# ──────────────────────────────────────────────────
if [[ "${MIHOMO_SKIP_AGENT:-0}" == "1" ]]; then
	info "MIHOMO_SKIP_AGENT=1，跳过 LaunchAgent"
	exit 0
fi

if [[ -z "$MIHOMO_BIN" ]]; then
	warn "mihomo not found in PATH, skipping LaunchAgent (brew bundle installs it)"
	exit 0
fi

mkdir -p "$HOME/Library/LaunchAgents"
cat >"$AGENT_PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key>
	<string>$AGENT_LABEL</string>
	<key>ProgramArguments</key>
	<array>
		<string>$MIHOMO_BIN</string>
		<string>-d</string>
		<string>$MIHOMO_DIR</string>
		<string>-f</string>
		<string>$MIHOMO_DIR/config.yaml</string>
	</array>
	<key>RunAtLoad</key>
	<true/>
	<key>KeepAlive</key>
	<true/>
	<key>StandardOutPath</key>
	<string>$MIHOMO_DIR/mihomo.log</string>
	<key>StandardErrorPath</key>
	<string>$MIHOMO_DIR/mihomo.log</string>
</dict>
</plist>
EOF

launchctl bootout "$AGENT_DOMAIN/$AGENT_LABEL" 2>/dev/null || true
# 等 launchd 真正卸载，否则 bootstrap 会撞上还在回收的 label（报 error 5）
for _ in $(seq 1 20); do
	launchctl print "$AGENT_DOMAIN/$AGENT_LABEL" >/dev/null 2>&1 || break
	sleep 0.5
done

if launchctl bootstrap "$AGENT_DOMAIN" "$AGENT_PLIST" 2>/dev/null; then
	info "LaunchAgent loaded: ${AGENT_LABEL} (log: ${MIHOMO_DIR}/mihomo.log)"
elif launchctl print "$AGENT_DOMAIN/$AGENT_LABEL" >/dev/null 2>&1; then
	# 已经加载（bootout 没生效）：直接重启，让新 plist / 新节点生效
	launchctl kickstart -k "$AGENT_DOMAIN/$AGENT_LABEL" >/dev/null 2>&1 || true
	info "LaunchAgent 已在运行，已重启: ${AGENT_LABEL}"
else
	warn "launchctl bootstrap failed, run it manually: launchctl bootstrap ${AGENT_DOMAIN} ${AGENT_PLIST}"
fi
