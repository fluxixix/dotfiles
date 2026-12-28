#!/bin/bash

# ──────────────────────────────────────────────────
# mihomo-selftest.sh — 终端代理链路闭环自检
#
# 覆盖「钥匙串订阅 → proxies.yaml → mihomo 配置 → LaunchAgent → 面板/分流」整条链路，
# 默认只读、不改动任何文件；唯一有破坏性的 KeepAlive 重启测试需要显式 --restart。
#
# 用法: bash scripts/mihomo-selftest.sh [选项]
#   （无参数）   跑全部只读检查
#   --offline    跳过需要联网的检查（订阅拉取、真实代理请求）
#   --restart    额外测试 KeepAlive：kill -9 掉 mihomo 后应自动拉起
#   -h, --help   显示本帮助
#
# 环境变量:
#   MIHOMO_CONFIG_DIR   配置根目录，默认 $HOME/.config
#   MIHOMO_SUB_SERVICE  Keychain service 名，默认 mihomo-sub
#   MIHOMO_AGENT_LABEL  LaunchAgent label，默认 local.mihomo
#   MIHOMO_SKIP_AGENT   =1 时跳过 LaunchAgent 相关检查
#   MIHOMO_API          外部控制器地址，默认 http://127.0.0.1:9090
#   MIHOMO_PROXY        本地代理地址，默认 http://127.0.0.1:<mihomo.env 里的端口>
#   NO_COLOR            非空时不输出颜色
#
# 退出码: 0 = 全部通过；1 = 有失败项；2 = 参数错误
# ──────────────────────────────────────────────────

set -Eeuo pipefail
IFS=$'\n\t'

if [[ -n "${NO_COLOR:-}" ]]; then
	GREEN=''
	YELLOW=''
	RED=''
	NC=''
else
	GREEN='\033[0;32m'
	YELLOW='\033[1;33m'
	RED='\033[0;31m'
	NC='\033[0m'
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
# shellcheck source=scripts/lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

CONFIG_DIR="${MIHOMO_CONFIG_DIR:-$HOME/.config}"
MIHOMO_DIR="$CONFIG_DIR/mihomo"
SUB_SERVICE="${MIHOMO_SUB_SERVICE:-mihomo-sub}"
AGENT_LABEL="${MIHOMO_AGENT_LABEL:-local.mihomo}"
AGENT_PLIST="$HOME/Library/LaunchAgents/$AGENT_LABEL.plist"
AGENT_DOMAIN="gui/$(id -u)"
# 端口的唯一真相源：mihomo/mihomo.env（MIHOMO_PORT）
MIHOMO_PORT="$(mihomo_port)" || {
	echo "读不到 mihomo 端口（mihomo/mihomo.env 不存在？）" >&2
	exit 1
}

API="${MIHOMO_API:-http://127.0.0.1:9090}"
PROXY_ADDR="${MIHOMO_PROXY:-http://127.0.0.1:$MIHOMO_PORT}"

OFFLINE=0
RESTART=0
PASSES=0
FAILURES=0
SKIPPED=0
TMP_DIR=""

pass() {
	echo -e "${GREEN}[✓]${NC} $*"
	PASSES=$((PASSES + 1))
}
note() {
	echo -e "${YELLOW}[!]${NC} $*"
}
skip() {
	echo -e "${YELLOW}[-]${NC} 跳过: $*"
	SKIPPED=$((SKIPPED + 1))
}
fail() {
	echo -e "${RED}[✗]${NC} $*" >&2
	FAILURES=$((FAILURES + 1))
}
section() { echo -e "\n${YELLOW}── $* ──${NC}"; }

usage() {
	cat <<'EOF'
用法: bash scripts/mihomo-selftest.sh [选项]

选项:
  --offline    跳过需要联网的检查（订阅拉取、真实代理请求）
  --restart    额外测试 KeepAlive：kill -9 掉 mihomo 后应自动拉起
  -h, --help   显示本帮助

退出码: 0 = 全部通过；1 = 有失败项；2 = 参数错误
EOF
}

while [[ $# -gt 0 ]]; do
	case "$1" in
		--offline) OFFLINE=1 ;;
		--restart) RESTART=1 ;;
		-h | --help)
			usage
			exit 0
			;;
		*)
			echo "未知参数: $1" >&2
			usage >&2
			exit 2
			;;
	esac
	shift
done

TMP_DIR="$(mktemp -d)"
trap '[[ -n "$TMP_DIR" && -d "$TMP_DIR" ]] && rm -r "$TMP_DIR" 2>/dev/null || true' EXIT

# ──────────────────────────────────────────────────
# 小工具
# ──────────────────────────────────────────────────

# 统计 proxies.yaml 里的节点数（顶层 proxies 列表，每项以 "- name:" 开头）
count_nodes() {
	local file="$1" n
	n="$(grep -c '^[[:space:]]*- name:' "$file" 2>/dev/null || true)"
	echo "${n:-0}"
}

file_mode() {
	stat -f '%Lp' "$1" 2>/dev/null || stat -c '%a' "$1" 2>/dev/null || echo ""
}

agent_pid() {
	launchctl print "$AGENT_DOMAIN/$AGENT_LABEL" 2>/dev/null | awk '/pid =/{print $3; exit}'
}

http_code() {
	# $1 = url，其余 = curl 额外参数；只输出状态码
	local url="$1" code
	shift
	code="$(curl -s -o /dev/null --connect-timeout 10 -m 20 -w '%{http_code}' "$@" "$url" 2>/dev/null)" || code="000"
	echo "${code:-000}"
}

fetch_sub() {
	# 拉订阅到 ${SUB_FILE}，结果写进全局 SUB_CODE / SUB_RC；$@ 为额外 curl 参数（如 -x 代理）
	local code rc
	code="$(curl -sL -H 'User-Agent: clash.meta' --connect-timeout 10 -m 30 -o "$SUB_FILE" -w '%{http_code}' "$@" "$SUB_URL" 2>/dev/null)" && rc=0 || rc=$?
	SUB_CODE="${code:-000}"
	SUB_RC="$rc"
}

api_get() {
	curl -s -m 10 "$API$1" 2>/dev/null || echo ""
}

# ──────────────────────────────────────────────────
# 1. 环境
# ──────────────────────────────────────────────────
section "环境"

MIHOMO_BIN="$(command -v mihomo 2>/dev/null || echo "")"
if [[ -n "$MIHOMO_BIN" ]]; then
	pass "mihomo 可执行: ${MIHOMO_BIN}（$("$MIHOMO_BIN" -v 2>/dev/null | head -1 || true)）"
else
	fail "PATH 里找不到 mihomo（brew install mihomo）"
fi

if command -v python3 >/dev/null 2>&1; then
	pass "python3 可用（sub2clash.py 依赖）"
else
	fail "找不到 python3，无法验证订阅转换"
fi

if [[ -f "$MIHOMO_DIR/config.yaml" ]]; then
	pass "配置存在: ${MIHOMO_DIR}/config.yaml"
else
	fail "缺少 ${MIHOMO_DIR}/config.yaml（先跑 scripts/restore.sh 软链配置）"
fi

# ──────────────────────────────────────────────────
# 2. 钥匙串里的订阅链接
# ──────────────────────────────────────────────────
section "钥匙串订阅"

SUB_URL=""
if SUB_URL="$(security find-generic-password -s "$SUB_SERVICE" -a "$USER" -w 2>/dev/null)"; then
	if [[ -n "$SUB_URL" ]]; then
		SUB_HOST="$(printf '%s' "$SUB_URL" | sed -E 's#^[a-zA-Z]+://([^/?]+).*#\1#')"
		pass "Keychain ${SUB_SERVICE} 里有订阅链接（host: ${SUB_HOST}，长度 ${#SUB_URL}）"
	else
		fail "Keychain ${SUB_SERVICE} 存在但密码为空（写入时漏了 -w，会静默存空密码）"
	fi
else
	fail "Keychain 里没有 service=${SUB_SERVICE} 的条目（security find-generic-password 读不到）"
fi

if [[ -n "$SUB_URL" && "$SUB_URL" != http*://* ]]; then
	fail "订阅链接不是 http(s) URL，当前值开头是: $(printf '%s' "$SUB_URL" | cut -c1-12)…（多半是 -w 后面跟了 -T 之类的参数）"
fi

# ──────────────────────────────────────────────────
# 3. 订阅可用性 + 转换（联网）
# ──────────────────────────────────────────────────
section "订阅 → 节点"

if [[ "$OFFLINE" -eq 1 ]]; then
	skip "订阅拉取与转换（--offline）"
elif [[ -z "$SUB_URL" ]]; then
	skip "订阅拉取与转换（没有可用的订阅链接）"
else
	SUB_FILE="$TMP_DIR/sub.txt"
	SUB_CODE="000"
	SUB_RC=0
	fetch_sub
	if [[ "$SUB_CODE" != "200" ]]; then
		note "直连拉取订阅失败（HTTP ${SUB_CODE}，curl exit ${SUB_RC}），改走本地代理 ${PROXY_ADDR} 重试"
		fetch_sub -x "$PROXY_ADDR"
	fi
	SUB_SIZE=0
	if [[ -f "$SUB_FILE" ]]; then
		SUB_SIZE="$(wc -c <"$SUB_FILE" | tr -d ' ')"
	fi
	if [[ "$SUB_CODE" == "200" && "${SUB_SIZE:-0}" -gt 0 ]]; then
		pass "订阅可拉取: HTTP ${SUB_CODE}，${SUB_SIZE} 字节"
	else
		fail "订阅拉取失败: HTTP ${SUB_CODE}，curl exit ${SUB_RC}（字节 ${SUB_SIZE:-0}）"
	fi

	FRESH="$TMP_DIR/proxies.fresh.yaml"
	if python3 "$DOTFILES_DIR/scripts/sub2clash.py" -o "$FRESH" "$SUB_URL" >"$TMP_DIR/convert.log" 2>&1; then
		FRESH_NODES="$(count_nodes "$FRESH")"
		if [[ "$FRESH_NODES" -gt 0 ]]; then
			pass "sub2clash.py 转换成功: ${FRESH_NODES} 个节点（$(tail -1 "$TMP_DIR/convert.log" || true)）"
		else
			fail "sub2clash.py 跑完但没有节点: $(tail -3 "$TMP_DIR/convert.log" || true)"
		fi
	else
		fail "sub2clash.py 失败: $(tail -3 "$TMP_DIR/convert.log" || true)"
	fi
fi

# ──────────────────────────────────────────────────
# 4. 落地的 proxies.yaml
# ──────────────────────────────────────────────────
section "proxies.yaml"

PROXIES_FILE="$MIHOMO_DIR/proxies.yaml"
FILE_NODES=0
if [[ -f "$PROXIES_FILE" ]]; then
	FILE_NODES="$(count_nodes "$PROXIES_FILE")"
	MODE="$(file_mode "$PROXIES_FILE")"
	pass "节点文件存在: ${PROXIES_FILE}（${FILE_NODES} 个节点，权限 ${MODE:-未知}）"
	if [[ "$FILE_NODES" -gt 0 ]]; then
		pass "节点数 > 0"
	else
		fail "节点文件里没有节点（订阅可能失效，重跑 bash scripts/mihomo-setup.sh）"
	fi
	if [[ "$MODE" == "600" ]]; then
		pass "节点文件权限 600（含节点凭证，不应放宽）"
	else
		fail "节点文件权限应为 600，当前 ${MODE:-未知}（chmod 600 ${PROXIES_FILE}）"
	fi
	if [[ -f "$TMP_DIR/proxies.fresh.yaml" ]]; then
		if diff -q <(grep -o 'name: "[^"]*"' "$PROXIES_FILE" 2>/dev/null || true) \
			<(grep -o 'name: "[^"]*"' "$TMP_DIR/proxies.fresh.yaml" 2>/dev/null || true) >/dev/null 2>&1; then
			pass "节点名与当前订阅一致"
		else
			note "节点名与当前订阅不一致（订阅轮换属正常；想刷新就跑 bash scripts/mihomo-setup.sh）"
		fi
	fi
else
	fail "缺少 ${PROXIES_FILE}（跑 bash scripts/mihomo-setup.sh 从钥匙串生成）"
fi

# ──────────────────────────────────────────────────
# 5. 配置校验
# ──────────────────────────────────────────────────
section "mihomo 配置校验"

if [[ -z "$MIHOMO_BIN" || ! -f "$MIHOMO_DIR/config.yaml" ]]; then
	skip "mihomo -t（缺 mihomo 或 config.yaml）"
elif "$MIHOMO_BIN" -t -d "$MIHOMO_DIR" -f "$MIHOMO_DIR/config.yaml" >"$TMP_DIR/test.log" 2>&1; then
	pass "mihomo -t 配置校验通过"
else
	fail "mihomo -t 失败: $(tail -3 "$TMP_DIR/test.log" || true)"
fi

# ──────────────────────────────────────────────────
# 6. LaunchAgent
# ──────────────────────────────────────────────────
section "LaunchAgent"

if [[ "${MIHOMO_SKIP_AGENT:-0}" == "1" ]]; then
	skip "LaunchAgent 检查（MIHOMO_SKIP_AGENT=1）"
elif [[ ! -f "$AGENT_PLIST" ]]; then
	fail "缺少 ${AGENT_PLIST}（跑 bash scripts/mihomo-setup.sh 安装自启）"
else
	if grep -q '<key>RunAtLoad</key>' "$AGENT_PLIST" && grep -q '<key>KeepAlive</key>' "$AGENT_PLIST"; then
		pass "plist 声明 RunAtLoad + KeepAlive: ${AGENT_PLIST}"
	else
		fail "plist 缺少 RunAtLoad / KeepAlive: ${AGENT_PLIST}"
	fi

	AGENT_OUT="$(launchctl print "$AGENT_DOMAIN/$AGENT_LABEL" 2>/dev/null || echo "")"
	if [[ -z "$AGENT_OUT" ]]; then
		fail "LaunchAgent 未加载: ${AGENT_LABEL}（launchctl bootstrap ${AGENT_DOMAIN} ${AGENT_PLIST}）"
	elif [[ "$AGENT_OUT" == *"state = running"* ]]; then
		pass "LaunchAgent 运行中: ${AGENT_LABEL}（pid $(agent_pid || echo '?')）"
	else
		fail "LaunchAgent 已加载但不在运行: ${AGENT_LABEL}（看日志 ${MIHOMO_DIR}/mihomo.log）"
	fi
fi

# ──────────────────────────────────────────────────
# 7. 外部控制器 / 面板
# ──────────────────────────────────────────────────
section "外部控制器与面板"

VERSION_JSON="$(api_get /version)"
if [[ "$VERSION_JSON" == *'"version"'* ]]; then
	pass "控制器在线: ${API}（$(printf '%s' "$VERSION_JSON" | sed -E 's/.*"version":"([^"]+)".*/\1/')）"
else
	fail "控制器无响应: ${API}/version（mihomo 没跑，或 external-controller 被改）"
fi

GROUP_JSON="$(api_get /proxies/PROXY)"
if [[ -n "$GROUP_JSON" ]]; then
	# PROXY 是 select 组，成员里除了 provider 的节点，还可能有 AUTO 这类分组，
	# 对账时要只数节点，否则会比 proxies.yaml 多出分组数
	ALL_PROXIES_JSON="$(api_get /proxies)"
	GROUP_INFO="$(printf '%s\n%s' "$GROUP_JSON" "$ALL_PROXIES_JSON" | python3 -c 'import json,sys
try:
    raw = sys.stdin.read()
    dec = json.JSONDecoder()
    objs, idx = [], 0
    while idx < len(raw):
        while idx < len(raw) and raw[idx] in " \n\t\r":
            idx += 1
        if idx >= len(raw):
            break
        obj, idx = dec.raw_decode(raw, idx)
        objs.append(obj)
    group = objs[0] if objs else {}
    allmap = objs[1] if len(objs) > 1 else {}
    groups = set()
    for name, p in (allmap.get("proxies") or {}).items():
        if p.get("type") in ("Selector", "URLTest", "Fallback", "LoadBalance"):
            groups.add(name)
    members = group.get("all", [])
    nodes = [n for n in members if n not in groups]
    print("%d\t%s\t%s\t%d" % (len(members), group.get("now", ""), group.get("type", ""), len(nodes)))
except Exception:
    print("0\t\t\t0")' 2>/dev/null || echo "0		0")"
	API_NODES="$(printf '%s' "$GROUP_INFO" | cut -f1)"
	API_NOW="$(printf '%s' "$GROUP_INFO" | cut -f2)"
	API_PROXY_NODES="$(printf '%s' "$GROUP_INFO" | cut -f4)"
	if [[ "${API_NODES:-0}" -gt 0 ]]; then
		pass "PROXY 分组: ${API_PROXY_NODES:-0} 个节点（组内共 ${API_NODES} 项，含分组），当前选中 ${API_NOW:-未知}"
	else
		fail "PROXY 分组没有节点（provider 没加载成功）"
	fi
	if [[ "$FILE_NODES" -gt 0 && "${API_PROXY_NODES:-0}" -gt 0 && "$FILE_NODES" != "$API_PROXY_NODES" ]]; then
		fail "PROXY 分组节点数（${API_PROXY_NODES}）与 proxies.yaml（${FILE_NODES}）不一致，mihomo 可能还在用旧文件（launchctl kickstart -k ${AGENT_DOMAIN}/${AGENT_LABEL}）"
	fi
else
	fail "读不到 ${API}/proxies/PROXY"
fi

PROVIDER_JSON="$(api_get /providers/proxies/sub)"
if [[ -n "$PROVIDER_JSON" ]]; then
	PROVIDER_INFO="$(printf '%s' "$PROVIDER_JSON" | python3 -c 'import json,sys
try:
    d = json.load(sys.stdin)
    ps = d.get("proxies", [])
    print("%d\t%d" % (len(ps), len([p for p in ps if p.get("alive")])))
except Exception:
    print("0\t0")' 2>/dev/null || echo "0	0")"
	pass "provider sub: $(printf '%s' "$PROVIDER_INFO" | cut -f1) 个节点，其中 $(printf '%s' "$PROVIDER_INFO" | cut -f2) 个已探测存活"
else
	note "读不到 ${API}/providers/proxies/sub（provider 名字不叫 sub 时可忽略）"
fi

UI_CODE="$(http_code "$API/ui/")"
if [[ "$UI_CODE" == "200" ]]; then
	pass "面板可访问: ${API}/ui/"
else
	fail "面板不可访问: ${API}/ui/ 返回 ${UI_CODE}（external-ui 目录缺失？）"
fi

# ──────────────────────────────────────────────────
# 8. 真实分流（联网）
# ──────────────────────────────────────────────────
section "真实请求与分流"

if [[ "$OFFLINE" -eq 1 ]]; then
	skip "真实代理请求（--offline）"
else
	CN_CODE="$(http_code "https://www.baidu.com" -x "$PROXY_ADDR")"
	if [[ "$CN_CODE" == "200" ]]; then
		pass "国内站点经 ${PROXY_ADDR} → HTTP 200"
	else
		fail "国内站点经 ${PROXY_ADDR} 失败: HTTP ${CN_CODE}"
	fi

	CN_IP="$(curl -s -m 20 -x "$PROXY_ADDR" https://myip.ipip.net 2>/dev/null || echo "")"
	if [[ "$CN_IP" == *中国* ]]; then
		pass "国内直连规则生效（出口: $(printf '%s' "$CN_IP" | tr -d '\n' | cut -c1-40)）"
	elif [[ -n "$CN_IP" ]]; then
		fail "国内站点没有走 DIRECT，出口不是国内 IP: $(printf '%s' "$CN_IP" | tr -d '\n' | cut -c1-40)"
	else
		note "拿不到国内出口 IP（myip.ipip.net 无响应），直连规则未验证"
	fi

	GL_CODE="$(http_code "https://www.google.com" -x "$PROXY_ADDR")"
	if [[ "$GL_CODE" == "200" ]]; then
		pass "境外站点经 ${PROXY_ADDR} → HTTP 200（MATCH,PROXY 兜底生效）"
	else
		fail "境外站点经 ${PROXY_ADDR} 失败: HTTP ${GL_CODE}（当前节点可能挂了，换一个节点再试）"
	fi

	EXIT_IP="$(curl -s -m 20 -x "$PROXY_ADDR" https://api.ipify.org 2>/dev/null || echo "")"
	if [[ -n "$EXIT_IP" ]]; then
		pass "代理出口 IP: ${EXIT_IP}"
	else
		note "拿不到代理出口 IP（api.ipify.org 无响应）"
	fi
fi

# ──────────────────────────────────────────────────
# 9. KeepAlive 重启（可选）
# ──────────────────────────────────────────────────
section "KeepAlive 重启"

if [[ "$RESTART" -ne 1 ]]; then
	skip "KeepAlive 重启测试（加 --restart 才跑，会 kill -9 当前进程）"
elif [[ "${MIHOMO_SKIP_AGENT:-0}" == "1" ]]; then
	skip "KeepAlive 重启测试（MIHOMO_SKIP_AGENT=1）"
else
	OLD_PID="$(agent_pid || echo "")"
	if [[ -z "$OLD_PID" ]]; then
		fail "拿不到当前 mihomo pid，无法测试 KeepAlive"
	else
		kill -9 "$OLD_PID" 2>/dev/null || true
		NEW_PID=""
		for _ in $(seq 1 20); do
			sleep 0.5
			NEW_PID="$(agent_pid || echo "")"
			if [[ -n "$NEW_PID" && "$NEW_PID" != "$OLD_PID" ]]; then
				break
			fi
		done
		if [[ -n "$NEW_PID" && "$NEW_PID" != "$OLD_PID" ]]; then
			pass "kill -9 后自动拉起: pid ${OLD_PID} → ${NEW_PID}"
		else
			fail "kill -9 后 10 秒内没有新进程（KeepAlive 没生效？）"
		fi

		for _ in $(seq 1 20); do
			if [[ "$(api_get /version)" == *'"version"'* ]]; then
				break
			fi
			sleep 0.5
		done
		if [[ "$(api_get /version)" == *'"version"'* ]]; then
			pass "重启后控制器恢复响应"
		else
			fail "重启后控制器仍无响应"
		fi

		if [[ "$OFFLINE" -eq 1 ]]; then
			skip "重启后真实代理请求（--offline）"
		else
			AFTER_CODE="$(http_code "https://www.google.com" -x "$PROXY_ADDR")"
			if [[ "$AFTER_CODE" == "200" ]]; then
				pass "重启后境外站点经代理 → HTTP 200"
			else
				fail "重启后境外站点经代理失败: HTTP ${AFTER_CODE}"
			fi
		fi
	fi
fi

# ──────────────────────────────────────────────────
# 汇总
# ──────────────────────────────────────────────────
section "汇总"
SUMMARY="${PASSES} 项通过 / ${FAILURES} 项失败"
if [[ "$SKIPPED" -gt 0 ]]; then
	SUMMARY="${SUMMARY} / ${SKIPPED} 项跳过"
fi
if [[ "$FAILURES" -eq 0 ]]; then
	echo -e "${GREEN}${SUMMARY}${NC}"
	exit 0
fi
echo -e "${RED}${SUMMARY}${NC}" >&2
exit 1
