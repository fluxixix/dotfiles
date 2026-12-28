#!/bin/bash

# ──────────────────────────────────────────────────
# mihomo-quota.sh — 查机场流量包用量
#
# 数据来自订阅链接的 subscription-userinfo 响应头（机场下发的流量信息），
# 只发一个 HEAD 请求，不下载订阅内容。订阅链接从钥匙串读，绝不打印明文。
#
# 用法: bash scripts/mihomo-quota.sh [选项]
#   （无参数）  显示流量包用量
#   --raw      只打印原始响应头里的 subscription-userinfo 行
#   --json     输出 JSON（给脚本消费）
#   -h, --help 显示本帮助
#
# 环境变量:
#   MIHOMO_SUB_SERVICE  Keychain service 名，默认 mihomo-sub
#   MIHOMO_PROXY        本地代理地址，默认 http://127.0.0.1:7890（直连失败时才用）
#   NO_COLOR            非空时不输出颜色
#
# 退出码: 0 = 查到用量；1 = 拿不到（没订阅 / 机场没给流量头）；2 = 参数错误
# ──────────────────────────────────────────────────

set -Eeuo pipefail
IFS=$'\n\t'

# 颜色：$'...' 是 ANSI-C quoting，变量里存的是真的 ESC 字节。
# 写成 '\033[...' 会变成字面量，终端上直接显示 \033[... 这种文本。
# 只在 stdout 是终端、且没设 NO_COLOR 时才启用。
if [[ -z "${NO_COLOR:-}" && -t 1 ]]; then
	COLORED=1
	C_OFF=$'\033[0m'
	C_BOLD=$'\033[1m'
	C_DIM=$'\033[2m'
	C_GRN=$'\033[32m'
	C_YEL=$'\033[33m'
	C_RED=$'\033[31m'
else
	COLORED=0
	C_OFF=""
	C_BOLD=""
	C_DIM=""
	C_GRN=""
	C_YEL=""
	C_RED=""
fi

SUB_SERVICE="${MIHOMO_SUB_SERVICE:-mihomo-sub}"
# 端口的唯一真相源：mihomo/mihomo.env（MIHOMO_PORT）
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
if [[ -f "$DOTFILES_DIR/mihomo/mihomo.env" ]]; then
	# shellcheck source=/dev/null
	source "$DOTFILES_DIR/mihomo/mihomo.env"
fi
MIHOMO_PORT="${MIHOMO_PORT:-7890}"

PROXY_ADDR="${MIHOMO_PROXY:-http://127.0.0.1:$MIHOMO_PORT}"
BAR_WIDTH=24

RAW_ONLY=0
AS_JSON=0

usage() {
	sed -n '2,20p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

die() {
	printf '%s%s%s\n' "$C_RED" "$*" "$C_OFF" >&2
	exit 1
}

while [[ $# -gt 0 ]]; do
	case "$1" in
	--raw)
		RAW_ONLY=1
		;;
	--json)
		AS_JSON=1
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

if ! SUB_URL="$(security find-generic-password -s "$SUB_SERVICE" -a "$USER" -w 2>/dev/null)" ||
	[[ -z "$SUB_URL" ]]; then
	die "钥匙串里读不到订阅（service=${SUB_SERVICE}），先跑 scripts/mihomo-setup.sh"
fi

SUB_HOST="$(printf '%s' "$SUB_URL" | sed -E 's#^[a-zA-Z]+://([^/?]+).*#\1#')"

# 订阅域名一般国内直连更稳（也不走机场流量），失败再回落到本地代理
HEADERS="$(curl -sI -m 20 "$SUB_URL" 2>/dev/null || true)"
if [[ -z "$HEADERS" ]]; then
	HEADERS="$(curl -sI -m 20 --proxy "$PROXY_ADDR" "$SUB_URL" 2>/dev/null || true)"
fi
if [[ -z "$HEADERS" ]]; then
	HEADERS="$(curl -s -m 25 -D - -o /dev/null --proxy "$PROXY_ADDR" "$SUB_URL" 2>/dev/null || true)"
fi

INFO="$(printf '%s\n' "$HEADERS" | grep -i '^subscription-userinfo:' | head -1 | tr -d '\r' || true)"

if [[ -z "$INFO" ]]; then
	die "订阅没有返回 subscription-userinfo 头（这个机场可能不提供流量信息）"
fi

if [[ "$RAW_ONLY" -eq 1 ]]; then
	printf '%s\n' "${INFO#*: }"
	exit 0
fi

upload="$(printf '%s' "$INFO" | grep -oE 'upload=[0-9]+' | cut -d= -f2 || true)"
download="$(printf '%s' "$INFO" | grep -oE 'download=[0-9]+' | cut -d= -f2 || true)"
total="$(printf '%s' "$INFO" | grep -oE 'total=[0-9]+' | cut -d= -f2 || true)"
expire="$(printf '%s' "$INFO" | grep -oE 'expire=[0-9]+' | cut -d= -f2 || true)"

upload="${upload:-0}"
download="${download:-0}"
total="${total:-0}"

used=$((upload + download))
remain=$((total - used))
[[ "$remain" -lt 0 ]] && remain=0

pct="$(awk -v u="$used" -v t="$total" 'BEGIN { if (t > 0) printf "%.1f", u * 100 / t; else print "0.0" }')"

fmt_bytes() {
	awk -v b="$1" 'BEGIN {
		split("B KiB MiB GiB TiB PiB", u, " ")
		i = 1
		while (b >= 1024 && i < 6) { b /= 1024; i++ }
		if (i == 1) printf "%d %s", b, u[i]
		else printf "%.1f %s", b, u[i]
	}'
}

NOW_EPOCH="$(date +%s)"
EXPIRE_DATE=""
DAYS_LEFT=""
DAILY=""
if [[ -n "$expire" && "$expire" -gt 0 ]]; then
	EXPIRE_DATE="$(date -r "$expire" '+%Y-%m-%d' 2>/dev/null || true)"
	DAYS_LEFT="$((expire - NOW_EPOCH))"
	DAYS_LEFT="$(awk -v d="$DAYS_LEFT" 'BEGIN { printf "%d", int(d / 86400) }')"
	DAILY="$(awk -v r="$remain" -v d="$DAYS_LEFT" 'BEGIN { if (d > 0) printf "%.2f", r / d / 1073741824; else print "0.00" }')"
fi

if [[ "$AS_JSON" -eq 1 ]]; then
	printf '{"host":"%s","upload":%s,"download":%s,"used":%s,"total":%s,"remain":%s,"percent":%s,"expire":%s,"days_left":%s}\n' \
		"$SUB_HOST" "$upload" "$download" "$used" "$total" "$remain" "$pct" "${expire:-0}" "${DAYS_LEFT:-0}"
	exit 0
fi

# 进度条：已用部分沿位置从绿经黄到红渐变，空槽暗灰；无色时靠实心/空心格区分
bar() {
	awk -v u="$pct" -v w="$BAR_WIDTH" -v colored="$COLORED" '
	function mix(a, b, t) { return int(a + (b - a) * t + 0.5) }
	function grad(p,    t, r, g, b) {
		if (p < 0.5) {
			t = p / 0.5
			r = mix(63, 224, t); g = mix(179, 178, t); b = mix(127, 62, t)
		} else {
			t = (p - 0.5) / 0.5
			r = mix(224, 222, t); g = mix(178, 95, t); b = mix(62, 88, t)
		}
		return sprintf("\033[38;2;%d;%d;%dm", r, g, b)
	}
	BEGIN {
		f = int((u + 0) / 100 * w + 0.5)
		if (f < 0) f = 0
		if (f > w) f = w
		s = ""
		for (i = 0; i < w; i++) {
			if (colored == "1") {
				if (i < f) s = s grad((w > 1 ? i / (w - 1) : 0)) "▰"
				else s = s "\033[38;2;60;60;66m▱"
			} else {
				s = s (i < f ? "▰" : "▱")
			}
		}
		if (colored == "1") s = s "\033[0m"
		printf "%s", s
	}'
}

# 百分比配色：不过半绿、80% 以上黄、再高红
pct_color() {
	[[ "$COLORED" -eq 1 ]] || return
	if awk -v p="$pct" 'BEGIN { exit !(p >= 80) }'; then
		printf '%s' "$C_RED"
	elif awk -v p="$pct" 'BEGIN { exit !(p >= 50) }'; then
		printf '%s' "$C_YEL"
	else
		printf '%s' "$C_GRN"
	fi
}

# 一行：标签 + 4 空格对齐（标签都是两个汉字，终端里占 4 列），值用亮色
row() {
	local label="$1" value="$2"
	printf '  %s%s%s    %s%s%s%s\n' "$C_DIM" "$label" "$C_OFF" "$C_BOLD" "$value" "$C_OFF"
}

printf '\n%s机场流量%s %s·%s %s\n' "$C_BOLD" "$C_OFF" "$C_DIM" "$C_OFF" "$SUB_HOST"
printf '  %s %s%6s%%%s\n' "$(bar)" "$(pct_color)" "$pct" "$C_OFF"
row "已用" "$(fmt_bytes "$used") / $(fmt_bytes "$total")"
row "剩余" "$(fmt_bytes "$remain")"
if [[ -n "$EXPIRE_DATE" ]]; then
	row "到期" "$EXPIRE_DATE (还有 $DAYS_LEFT 天)"
	row "日均" "$DAILY GiB/天"
fi
printf '  %s↑ 上传 %s   ↓ 下载 %s%s\n' "$C_DIM" "$(fmt_bytes "$upload")" "$(fmt_bytes "$download")" "$C_OFF"

if [[ "$total" -gt 0 ]] && awk -v r="$remain" -v t="$total" 'BEGIN { exit !(r * 100 / t < 20) }'; then
	printf '\n  %s⚠ 剩余不足 20%%，省着点用（mhb --all 一次 45MB）%s\n' "$C_YEL" "$C_OFF"
elif [[ "$total" -gt 0 ]] && awk -v u="$used" -v t="$total" 'BEGIN { exit !(u * 100 / t < 10) }'; then
	printf '\n  %s✓ 流量还充裕%s\n' "$C_GRN" "$C_OFF"
fi
