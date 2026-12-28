#!/bin/bash

# ──────────────────────────────────────────────────
# mihomo-bench.sh — 实测各节点到 GitHub 的下载速度并切到最快的
#
# 为什么需要它：AUTO 分组按延迟选节点，但延迟和带宽是两回事——实测同一时刻
# 延迟最低的节点未必下载最快，而且节点带宽本身波动很大（同一节点不同轮次能差
# 4 倍）。想要"此刻最快的 GitHub 下载"就得真下个文件量一量，本脚本干这件事。
#
# 用法: bash scripts/mihomo-bench.sh [选项]
#   （无参数）    测速候选节点（港/日/新主力节点，约 20 个），测完切到最快的
#   --all        测所有存活节点（更全，但流量消耗大得多）
#   --url URL    换测速文件（默认用 GitHub 上的 1.2MB 文件）
#   --keep       只测速不切换节点
#   --auto       测完切回 AUTO 组（交给 url-test 自动选）
#   -h, --help   显示本帮助
#
# 流量开销: 每个节点下载一次测速文件（默认 1.2MB）。候选集约 25MB，--all 约 45MB。
#
# 环境变量:
#   MIHOMO_API    外部控制器地址，默认 http://127.0.0.1:9090
#   MIHOMO_PROXY  本地代理地址，默认 http://127.0.0.1:<mihomo.env 里的端口>
#   NO_COLOR      非空时不输出颜色
#
# 退出码: 0 = 测速完成；1 = 环境不可用；2 = 参数错误
# ──────────────────────────────────────────────────

set -Eeuo pipefail
IFS=$'\n\t'

# 颜色：$'...' 是 ANSI-C quoting，变量里存的是真的 ESC 字节。
# 写成 '\033[...' 会变成字面量，终端上直接显示 \033[... 这种文本。
# 只在 stdout 是终端、且没设 NO_COLOR 时才启用。
if [[ -z "${NO_COLOR:-}" && -t 1 ]]; then
	C_OFF=$'\033[0m'
	C_BOLD=$'\033[1m'
	C_YEL=$'\033[33m'
	C_RED=$'\033[31m'
	C_GRN=$'\033[32m'
else
	C_OFF=""
	C_BOLD=""
	C_YEL=""
	C_RED=""
	C_GRN=""
fi

# 端口的唯一真相源：mihomo/mihomo.env（MIHOMO_PORT）
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"
MIHOMO_PORT="$(mihomo_port)" || {
	echo "读不到 mihomo 端口（mihomo/mihomo.env 不存在？）" >&2
	exit 1
}

API="${MIHOMO_API:-http://127.0.0.1:9090}"
PROXY_ADDR="${MIHOMO_PROXY:-http://127.0.0.1:$MIHOMO_PORT}"

# 默认测速文件放在 GitHub 上：测的是"到 GitHub 的实际下载速度"，
# 而不是某个测速站的速度（后者瓶颈在对方，测出来的排序和 GitHub 对不上）。
TEST_URL="${MIHOMO_BENCH_URL:-https://raw.githubusercontent.com/mrdoob/three.js/r160/build/three.module.js}"
TIMEOUT="${MIHOMO_BENCH_TIMEOUT:-30}"

TEST_ALL=0
KEEP=0
GO_AUTO=0
ORIGINAL=""

usage() {
	sed -n '2,26p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

die() {
	printf '%s%s%s\n' "$C_RED" "$*" "$C_OFF" >&2
	exit 1
}

info() {
	printf '%s%s%s\n' "$C_GRN" "$*" "$C_OFF"
}

while [[ $# -gt 0 ]]; do
	case "$1" in
	--all)
		TEST_ALL=1
		;;
	--keep)
		KEEP=1
		;;
	--auto)
		GO_AUTO=1
		;;
	--url)
		shift
		[[ $# -gt 0 ]] || die "--url 需要一个 URL"
		TEST_URL="$1"
		;;
	-h | --help)
		usage
		exit 0
		;;
	*)
		usage
		die "未知参数: $1"
		;;
	esac
	shift
done

command -v curl >/dev/null 2>&1 || die "缺少 curl"
command -v jq >/dev/null 2>&1 || die "缺少 jq（brew install jq）"

if ! curl -fsS -m 5 "$API/version" >/dev/null 2>&1; then
	die "连不上 mihomo 控制 API：${API}（mihomo 起了吗？看看 ${MIHOMO_PORT} / 9090 有没有在监听）"
fi

if ! lsof -nP -iTCP:"$MIHOMO_PORT" -sTCP:LISTEN >/dev/null 2>&1; then
	die "本地代理口 ${MIHOMO_PORT} 没在监听，mihomo 可能没启动"
fi

GROUP_JSON="$(curl -fsS -m 10 "$API/proxies/PROXY" 2>/dev/null)" || die "读不到 PROXY 分组"
ORIGINAL="$(printf '%s' "$GROUP_JSON" | jq -r '.now // empty')"
[[ -n "$ORIGINAL" ]] || die "PROXY 分组里没有当前节点"

ALL_NODES="$(printf '%s' "$GROUP_JSON" | jq -r '.all[]? // empty')"
[[ -n "$ALL_NODES" ]] || die "PROXY 分组里没有节点"

# 候选集：港 / 日 / 新加坡的主力节点。排除「下载专用」（TLS 握手直接失败）和
# 「免费」节点（延迟测不出、稳定性差）。--all 则测全部存活节点。
if [[ "$TEST_ALL" -eq 1 ]]; then
	CANDIDATES="$(printf '%s\n' "$ALL_NODES" | grep -Ev '下载专用|免费|^AUTO$' || true)"
else
	CANDIDATES="$(printf '%s\n' "$ALL_NODES" | grep -E '香港|日本|新加坡' | grep -Ev '下载专用|免费|^AUTO$' || true)"
fi
[[ -n "$CANDIDATES" ]] || die "没有可测的节点"

NODE_COUNT="$(printf '%s\n' "$CANDIDATES" | wc -l | tr -d ' ')"
printf '%s%s%s\n' "$C_BOLD" "mihomo-bench：测 ${NODE_COUNT} 个节点，测速文件 ${TEST_URL}" "$C_OFF"
printf '%s\n' "（每个节点下载一次测速文件，流量约 $((NODE_COUNT * 13 / 10))MB）"

switch_to() {
	local name="$1"
	printf '{"name":"%s"}' "$name" |
		curl -fsS -m 10 -X PUT "$API/proxies/PROXY" \
			-H 'Content-Type: application/json' -d @- >/dev/null 2>&1
}

measure() {
	# 输出 "字节每秒 耗时秒 http码"，失败输出 "0 0 000"
	local out=""
	out="$(curl -sL -o /dev/null -m "$TIMEOUT" \
		--proxy "$PROXY_ADDR" \
		-w '%{speed_download} %{time_total} %{http_code}' \
		"$TEST_URL" 2>/dev/null)" || true
	# curl 失败时也会打出 -w 模板（速度 0、码 000），取前三个字段即可
	printf '%s' "$out" | awk 'NF>=3 {print $1, $2, $3} END {if (NR==0) print "0 0 000"}'
}

RESULTS=""
while IFS= read -r node; do
	[[ -n "$node" ]] || continue
	switch_to "$node"
	sleep 0.8
	out="$(measure)"
	speed="$(printf '%s' "$out" | awk '{print $1}')"
	secs="$(printf '%s' "$out" | awk '{print $2}')"
	code="$(printf '%s' "$out" | awk '{print $3}')"
	if [[ "$code" != "200" ]] || [[ "${speed%%.*}" -lt 1 ]]; then
	printf '  %-28s %s\n' "$node" "${C_YEL}失败 (http=$code)${C_OFF}"
	continue
	fi
	kbs="$(awk -v b="$speed" 'BEGIN{printf "%.0f", b/1024}')"
	printf '  %-28s %8s KB/s  %5.1fs\n' "$node" "$kbs" "$secs"
	RESULTS+="$kbs"$'\t'"$node"$'\n'
done <<<"$CANDIDATES"

[[ -n "$RESULTS" ]] || {
	switch_to "$ORIGINAL"
	die "所有节点都测失败了"
}

BEST="$(printf '%s' "$RESULTS" | sort -rn | head -1 | cut -f2)"
BEST_KB="$(printf '%s' "$RESULTS" | sort -rn | head -1 | cut -f1)"

printf '\n%s最快：%s（%s KB/s）%s\n' "$C_BOLD" "$BEST" "$BEST_KB" "$C_OFF"

if [[ "$KEEP" -eq 1 ]]; then
	switch_to "$ORIGINAL"
	printf '%s已保持原节点：%s%s\n' "$C_GRN" "$ORIGINAL" "$C_OFF"
elif [[ "$GO_AUTO" -eq 1 ]]; then
	switch_to "AUTO"
	printf '%s已切回 AUTO 组%s\n' "$C_GRN" "$C_OFF"
else
	switch_to "$BEST"
	printf '%s已切到 %s%s\n' "$C_GRN" "$BEST" "$C_OFF"
	printf '  想要自动选节点：mhb --auto\n'
fi
