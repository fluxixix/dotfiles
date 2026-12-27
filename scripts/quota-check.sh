#!/bin/bash

# ──────────────────────────────────────────────────
# quota-check.sh — 在终端展示 / 提示 magpie 各 provider 的额度
#
# 用法: bash scripts/quota-check.sh [选项]
#   （无参数）  超阈值时向 stderr 打印警告；没有超阈值就什么都不输出
#   --status   打印额度概览：按 provider 分组、进度条、颜色，外加近 30 天用量小节
#   --fresh    忽略缓存，重新查询一次再决定是否警告
#   --no-color 不输出颜色（管道里默认就是无色）
#   -h, --help 显示本帮助
#
# 环境变量:
#   QUOTA_WARN_PERCENT  窗口已用百分比达到该值时警告（默认 80）
#   QUOTA_MIN_BALANCE   余额低于该值时警告（默认 20）
#   QUOTA_MAX_AGE_MIN   缓存有效期，分钟（默认 30）；有效期内直接复用上次结果
#   QUOTA_CACHE_DIR     缓存目录（默认 ~/.cache/magpie-quota）
#   MAGPIE_BIN          指定 magpie 可执行文件
#   NO_COLOR            非空时不输出颜色
#
# fish 的 quota_warn 会在每次开新 shell 时调用它（见 fish/functions/quota_warn.fish），
# 所以默认走缓存：不打网络、几乎零延迟。缓存里存的是 magpie 的原始 JSON，
# 渲染（颜色、进度条）每次重新做，所以缓存命中时外观与实时查询完全一致。
# ──────────────────────────────────────────────────

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# fish 里的 PATH 未必包含 Homebrew，而 magpie / jq 常在这两处
export PATH="/opt/homebrew/bin:/usr/local/bin:$HOME/.local/bin:$PATH"

WARN_PERCENT="${QUOTA_WARN_PERCENT:-80}"
MIN_BALANCE="${QUOTA_MIN_BALANCE:-20}"
MAX_AGE_MIN="${QUOTA_MAX_AGE_MIN:-30}"
CACHE_DIR="${QUOTA_CACHE_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/magpie-quota}"
CACHE_FILE="$CACHE_DIR/last"

# 字段分隔符：不能用 tab（read 会把连续的 IFS 空白折叠，空字段就丢了）
SEP=$'\x1f'

BAR_WIDTH=16
RULE="────────────────────────────────────────────────────────────"

MODE="warn"
FRESH=0
OPT_NO_COLOR=0

C_OFF=""
C_BOLD=""
C_DIM=""
C_RED=""
C_YEL=""
C_GRN=""

COLORED=0
BG_RED=""
BG_YEL=""
BG_GRN=""
BG_TRACK=""
TICK_FG=""

usage() {
	cat <<'EOF'
用法: bash scripts/quota-check.sh [选项]

选项:
  （无参数）  超阈值时向 stderr 打印警告，否则不输出
  --status   打印额度概览（分组 + 进度条 + 颜色 + 用量小节，始终重新查询）
  --fresh    忽略缓存，重新查询一次
  --no-color 不输出颜色
  -h, --help 显示本帮助

环境变量: QUOTA_WARN_PERCENT / QUOTA_MIN_BALANCE / QUOTA_MAX_AGE_MIN /
          QUOTA_CACHE_DIR / MAGPIE_BIN / NO_COLOR
EOF
}

while [[ $# -gt 0 ]]; do
	case "$1" in
		--status) MODE="status" ;;
		--fresh) FRESH=1 ;;
		--no-color) OPT_NO_COLOR=1 ;;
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

# ──────────────────────────────────────────────────
# Helpers
# ──────────────────────────────────────────────────
# 开 shell 时调用，失败不该打扰人：只有 --status 才把原因打印出来
fail() {
	if [[ "$MODE" == "status" ]]; then
		printf 'quota-check: %s\n' "$1" >&2
	fi
	exit 1
}

init_colors() {
	if [[ $OPT_NO_COLOR -eq 0 && -z "${NO_COLOR:-}" && -t "$1" ]]; then
		COLORED=1
		C_OFF=$'\033[0m'
		C_BOLD=$'\033[1m'
		C_DIM=$'\033[2m'
		C_RED=$'\033[31m'
		C_YEL=$'\033[33m'
		C_GRN=$'\033[32m'
		# 进度条用背景色块：已用=状态色，空槽=暗灰，阈值处一道亮竖线
		BG_RED="41"
		BG_YEL="43"
		BG_GRN="42"
		BG_TRACK="48;5;238"
		TICK_FG="97"
	else
		COLORED=0
		C_OFF=""
		C_BOLD=""
		C_DIM=""
		C_RED=""
		C_YEL=""
		C_GRN=""
		BG_RED=""
		BG_YEL=""
		BG_GRN=""
		BG_TRACK=""
		TICK_FG=""
	fi
}

find_magpie() {
	local candidate
	if [[ -n "${MAGPIE_BIN:-}" && -x "${MAGPIE_BIN}" ]]; then
		printf '%s' "$MAGPIE_BIN"
		return 0
	fi
	if command -v magpie >/dev/null 2>&1; then
		command -v magpie
		return 0
	fi
	for candidate in "$HOME/.local/bin/magpie" /Applications/magpie.app/Contents/MacOS/magpie; do
		if [[ -x "$candidate" ]]; then
			printf '%s' "$candidate"
			return 0
		fi
	done
	return 1
}

# bash 3.2 不支持浮点比较，交给 awk
num_ge() { awk -v a="$1" -v b="$2" 'BEGIN { exit !(a + 0 >= b + 0) }'; }
num_lt() { awk -v a="$1" -v b="$2" 'BEGIN { exit !(a + 0 < b + 0) }'; }
num_round() { awk -v a="$1" 'BEGIN { printf "%.0f", a + 0 }'; }

# 2027-01-09T00:00:00Z / 2027-01-02T20:59:14.329+08:00 → 01-09 08:00（本地时区）
fmt_reset() {
	local raw="$1" norm out
	[[ -n "$raw" ]] || return 0
	norm="$(printf '%s' "$raw" | sed -E 's/\.[0-9]+//; s/Z$/+0000/; s/([+-][0-9]{2}):([0-9]{2})$/\1\2/')"
	if out="$(date -j -f '%Y-%m-%dT%H:%M:%S%z' "$norm" '+%m-%d %H:%M' 2>/dev/null)"; then
		printf '%s' "$out"
	fi
}

reset_epoch() {
	local raw="$1" norm
	[[ -n "$raw" ]] || return 0
	norm="$(printf '%s' "$raw" | sed -E 's/\.[0-9]+//; s/Z$/+0000/; s/([+-][0-9]{2}):([0-9]{2})$/\1\2/')"
	date -j -f '%Y-%m-%dT%H:%M:%S%z' "$norm" '+%s' 2>/dev/null || true
}

# 距离重置还有多久：3 小时 39 分后 / 12 天后
rel_from_epoch() {
	local epoch="$1" diff
	[[ -n "$epoch" ]] || return 0
	diff=$((epoch - NOW_EPOCH))
	awk -v d="$diff" 'BEGIN {
		if (d < 0) exit
		if (d < 90) { print "1 分钟内"; exit }
		if (d < 3600) { printf "%d 分钟后", d / 60; exit }
		if (d < 86400) { printf "%d 小时 %d 分后", int(d / 3600), int((d % 3600) / 60); exit }
		printf "%d 天后", int(d / 86400)
	}'
}

# 进度条：$1 已用百分比，$2 填充背景色 SGR，$3 阈值百分比（0 = 不画刻度）
# 有颜色时用背景色块——不依赖字体里 ░ 的渲染；无色时退回 █ / ·
bar_of() {
	awk -v u="$1" -v w="$BAR_WIDTH" -v fill="$2" -v track="$BG_TRACK" \
		-v tick="$3" -v tickfg="$TICK_FG" -v colored="$COLORED" 'BEGIN {
		f = int((u + 0) / 100 * w + 0.5)
		if (f < 0) f = 0
		if (f > w) f = w
		tcol = -1
		if (tick + 0 > 0) {
			tcol = int(tick / 100 * w + 0.5) - 1
			if (tcol < 0) tcol = 0
			if (tcol > w - 1) tcol = w - 1
		}
		s = ""
		for (i = 0; i < w; i++) {
			if (colored == "1") {
				bg = (i < f ? fill : track)
				if (i == tcol) s = s "\033[" tickfg "m\033[" bg "m│"
				else s = s "\033[" bg "m "
			} else if (i == tcol) {
				s = s "│"
			} else {
				s = s (i < f ? "█" : "·")
			}
		}
		if (colored == "1") s = s "\033[0m"
		printf "%s", s
	}'
}

# 缓存首行是时间戳，其后是上次 magpie quota --json 的原始输出
cached_json() {
	[[ -f "$CACHE_FILE" ]] || return 1
	local stamp age
	((MAX_AGE_MIN > 0)) || return 1
	stamp="$(head -n 1 "$CACHE_FILE" 2>/dev/null || true)"
	[[ "$stamp" =~ ^[0-9]+$ ]] || return 1
	age=$((NOW_EPOCH - stamp))
	((age >= 0)) || return 1
	((age <= MAX_AGE_MIN * 60)) || return 1
	tail -n +2 "$CACHE_FILE"
}

NOW_EPOCH="$(date +%s)"

# ──────────────────────────────────────────────────
# 取数据：警告模式优先用缓存，概览模式始终实时查询
# ──────────────────────────────────────────────────
JSON=""
if [[ "$MODE" == "warn" && $FRESH -eq 0 ]]; then
	if JSON="$(cached_json)" && [[ -n "$JSON" ]]; then
		:
	else
		JSON=""
	fi
fi

if [[ -z "$JSON" ]]; then
	MAGPIE="$(find_magpie)" || fail "找不到 magpie"
	command -v jq >/dev/null 2>&1 || fail "缺少 jq（brew install jq）"
	JSON="$("$MAGPIE" quota --json 2>/dev/null)" || fail "magpie quota --json 执行失败"
	printf '%s' "$JSON" | jq -e . >/dev/null 2>&1 || fail "magpie quota --json 的输出不是合法 JSON"

	if [[ "$MODE" == "warn" ]]; then
		if mkdir -p "$CACHE_DIR" 2>/dev/null; then
			{
				printf '%s\n' "$NOW_EPOCH"
				printf '%s' "$JSON"
			} >"$CACHE_FILE.tmp" 2>/dev/null && mv -f "$CACHE_FILE.tmp" "$CACHE_FILE"
		fi
	fi
fi

# 每条记录一行，字段：id / kind / label / window / used / remaining /
# balance 文本 / resetsAt / cached（读不到上游、只有缓存时为 cached）
RECORDS="$(printf '%s' "$JSON" | jq -r '
	(if type == "array" then . elif has("providers") then .providers else [.] end)
	| .[]
	| . as $p
	| ($p.provider // "?") as $id
	| ($p.name // $id) as $label
	| (if ($p.readError // "") == "" then "" else "cached" end) as $cached
	| if ((($p.kind // "") == "balance") or (($p.balance // null) != null and (($p.windows // []) | length) == 0)) then
			[$id, "balance", $label, "", "", "", ($p.balance | tostring), "", $cached]
		else
			($p.windows // [])[]
			| . as $w
			| ($w.name // "window") as $wname
			| if ($w.aside // false) == true then
					[$id, "aside", $label, $wname, "", "",
					 (($w.balance // 0) | tostring) + " " + ($w.unit // ""), ($w.resetsAt // ""), $cached]
				else
					[$id, "pct", $label, $wname,
					 (($w.used // 0) | tostring), (($w.remaining // 0) | tostring), "", ($w.resetsAt // ""), $cached]
				end
		end
	| map(tostring) | join("\u001f")
')"

# ──────────────────────────────────────────────────
# 判定阈值
# ──────────────────────────────────────────────────
# 接近阈值（≥ 阈值的 75%）标黄，超阈值标红
YEL_PERCENT="$(awk -v t="$WARN_PERCENT" 'BEGIN { printf "%g", t * 0.75 }')"

R_ID=()
R_LABEL=()
R_KIND=()
R_WNAME=()
R_USED=()
R_REMAIN=()
R_BALTEXT=()
R_RESET_ABS=()
R_RESET_REL=()
R_CACHED=()
R_WARN=()

while IFS="$SEP" read -r id kind label wname used remaining baltext resets cached; do
	[[ -n "$id" ]] || continue

	warn=0
	case "$kind" in
		pct)
			if num_ge "$used" "$WARN_PERCENT"; then
				warn=1
			fi
			;;
		balance)
			num="${baltext//[^0-9.-]/}"
			if [[ -n "$num" ]] && num_lt "$num" "$MIN_BALANCE"; then
				warn=1
			fi
			;;
	esac

	R_ID+=("$id")
	R_LABEL+=("$label")
	R_KIND+=("$kind")
	R_WNAME+=("$wname")
	R_USED+=("$used")
	R_REMAIN+=("$remaining")
	R_BALTEXT+=("$baltext")
	R_RESET_ABS+=("$(fmt_reset "$resets")")
	R_RESET_REL+=("$(rel_from_epoch "$(reset_epoch "$resets")")")
	R_CACHED+=("$cached")
	R_WARN+=("$warn")
done <<<"$RECORDS"

# ──────────────────────────────────────────────────
# 警告模式：只列超阈值的项，带进度条与颜色
# ──────────────────────────────────────────────────
render_warnings() {
	init_colors 2
	local i n name name_w=20 pad abs rel reset_txt cached_txt bar used_r rem_r
	n=${#R_ID[@]}

	# 名称列宽：按显示宽度算（纯 ASCII 名字 + 固定的「 余额」宽度）
	i=0
	while [[ $i -lt $n ]]; do
		if [[ "${R_WARN[$i]}" == "1" ]]; then
			if [[ "${R_KIND[$i]}" == "pct" ]]; then
				name="${R_LABEL[$i]}: ${R_WNAME[$i]}"
				(( ${#name} > name_w )) && name_w=${#name}
			else
				name="${R_LABEL[$i]} 余额"
				(( ${#R_LABEL[$i]} + 5 > name_w )) && name_w=$(( ${#R_LABEL[$i]} + 5 ))
			fi
		fi
		i=$((i + 1))
	done
	(( name_w > 36 )) && name_w=36

	printf '%s⚠ magpie 额度告急%s %s（阈值：窗口 ≥%s%% · 余额 <%s）%s\n' \
		"$C_YEL" "$C_OFF" "$C_DIM" "$WARN_PERCENT" "$MIN_BALANCE" "$C_OFF" >&2

	i=0
	while [[ $i -lt $n ]]; do
		[[ "${R_WARN[$i]}" == "1" ]] || {
			i=$((i + 1))
			continue
		}

		abs="${R_RESET_ABS[$i]}"
		rel="${R_RESET_REL[$i]}"
		reset_txt=""
		if [[ -n "$abs" ]]; then
			reset_txt="${abs} 重置"
			if [[ -n "$rel" ]]; then
				reset_txt="${reset_txt}（${rel}）"
			fi
		fi
		cached_txt=""
		if [[ "${R_CACHED[$i]}" == "cached" ]]; then
			cached_txt="（缓存，数据可能过期）"
		fi

		if [[ "${R_KIND[$i]}" == "pct" ]]; then
			name="${R_LABEL[$i]}: ${R_WNAME[$i]}"
			pad=""
			while (( ${#name} + ${#pad} < name_w )); do
				pad="${pad} "
			done
			bar="$(bar_of "${R_USED[$i]}" "$BG_RED" "$WARN_PERCENT")"
			used_r="$(num_round "${R_USED[$i]}")"
			rem_r="$(num_round "${R_REMAIN[$i]}")"
			printf '  %s%s%s%s %s %s%4s%%%s  %s剩 %3s%%%s  %s%s%s%s%s\n' \
				"$C_RED" "$name" "$pad" "$C_OFF" \
				"$bar" \
				"$C_BOLD$C_RED" "$used_r" "$C_OFF" \
				"$C_DIM" "$rem_r" "$C_OFF" \
				"$C_DIM" "$reset_txt" "$cached_txt" "$C_OFF" "$C_RED ⚠$C_OFF" >&2
		else
			name="${R_LABEL[$i]} 余额"
			pad=""
			while (( ${#R_LABEL[$i]} + 5 + ${#pad} < name_w )); do
				pad="${pad} "
			done
			printf '  %s%s%s%s %s%s%s  %s低于 %s%s%s\n' \
				"$C_RED" "$name" "$pad" "$C_OFF" \
				"$C_RED" "${R_BALTEXT[$i]}" "$C_OFF" \
				"$C_DIM" "$MIN_BALANCE" "$cached_txt" "$C_RED ⚠$C_OFF" >&2
		fi
		i=$((i + 1))
	done

	printf '  %squota 看全部 · quota check 重查%s\n' "$C_DIM" "$C_OFF" >&2
}

# ──────────────────────────────────────────────────
# 概览模式：分组、进度条、颜色，外加用量小节
# ──────────────────────────────────────────────────
render_status() {
	init_colors 1
	local i n last_id="" warn_count=0 prov_count=0 cached_any=0
	local id label kind wname used remaining baltext abs rel color mark bar used_r rem_r reset_txt num
	local name_color pct_color
	n=${#R_ID[@]}

	printf '%smagpie 额度概览%s %s（警告阈值：窗口 ≥%s%% · 余额 <%s）%s\n' \
		"$C_BOLD" "$C_OFF" "$C_DIM" "$WARN_PERCENT" "$MIN_BALANCE" "$C_OFF"
	printf '%s%s%s\n' "$C_DIM" "$RULE" "$C_OFF"

	i=0
	while [[ $i -lt $n ]]; do
		id="${R_ID[$i]}"
		label="${R_LABEL[$i]}"
		kind="${R_KIND[$i]}"
		wname="${R_WNAME[$i]}"
		used="${R_USED[$i]}"
		remaining="${R_REMAIN[$i]}"
		baltext="${R_BALTEXT[$i]}"
		abs="${R_RESET_ABS[$i]}"
		rel="${R_RESET_REL[$i]}"
		if [[ "${R_CACHED[$i]}" == "cached" ]]; then
			cached_any=1
		fi

		if [[ "$id" != "$last_id" ]]; then
			if [[ -n "$last_id" ]]; then
				printf '\n'
			fi
			printf '%s%s%s\n' "$C_BOLD" "$label" "$C_OFF"
			last_id="$id"
			prov_count=$((prov_count + 1))
		fi

		reset_txt=""
		if [[ -n "$abs" ]]; then
			reset_txt="${abs} 重置"
			if [[ -n "$rel" ]]; then
				reset_txt="${reset_txt}（${rel}）"
			fi
		fi

		mark=""
		case "$kind" in
			pct)
				used_r="$(num_round "$used")"
				rem_r="$(num_round "$remaining")"
				name_color=""
				pct_color=""
				if num_ge "$used" "$WARN_PERCENT"; then
					bar="$(bar_of "$used" "$BG_RED" "$WARN_PERCENT")"
					name_color="$C_RED"
					pct_color="$C_BOLD$C_RED"
					mark="${C_RED}  ⚠${C_OFF}"
					warn_count=$((warn_count + 1))
				elif num_ge "$used" "$YEL_PERCENT"; then
					bar="$(bar_of "$used" "$BG_YEL" "$WARN_PERCENT")"
				else
					bar="$(bar_of "$used" "$BG_GRN" "$WARN_PERCENT")"
				fi
				printf '  %s%-12s%s %s %s%4s%%%s  %s剩 %3s%%%s  %s%s%s%s\n' \
					"$name_color" "$wname" "$C_OFF" "$bar" \
					"$pct_color" "$used_r" "$C_OFF" \
					"$C_DIM" "$rem_r" "$C_OFF" \
					"$C_DIM" "$reset_txt" "$C_OFF" "$mark"
				;;
			balance)
				num="${baltext//[^0-9.-]/}"
				if [[ -n "$num" ]] && num_lt "$num" "$MIN_BALANCE"; then
					color="$C_RED"
					mark="${C_RED}  ⚠${C_OFF}"
					warn_count=$((warn_count + 1))
				else
					color="$C_GRN"
				fi
				# 「余额」占 4 列显示宽度，补 9 个空格对齐到进度条那一列
				printf '  %s余额         %s%s%s%s\n' "$C_OFF" "$color" "$baltext" "$C_OFF" "$mark"
				;;
			aside)
				# 套餐外的额外用量（如 kimi 的 Extra usage），只展示不警告
				printf '  %-12s %s余额 %s%s\n' "$wname" "$C_DIM" "$baltext" "$C_OFF"
				;;
		esac
		i=$((i + 1))
	done

	printf '\n'
	if [[ $warn_count -gt 0 ]]; then
		printf '%s%d 项超阈值 ⚠%s %s·%s ' "$C_RED" "$warn_count" "$C_OFF" "$C_DIM" "$C_OFF"
	fi
	printf '%s%d 个 provider%s\n' "$C_DIM" "$prov_count" "$C_OFF"
	if [[ $cached_any -eq 1 ]]; then
		printf '%s部分数据来自 magpie 本地缓存（上游读取失败），可能过期%s\n' "$C_YEL" "$C_OFF"
	fi
}

# ──────────────────────────────────────────────────
# 输出
# ──────────────────────────────────────────────────
if [[ "$MODE" == "status" ]]; then
	render_status
	if [[ -f "$SCRIPT_DIR/usage.sh" ]]; then
		printf '\n'
		if [[ $OPT_NO_COLOR -eq 1 || -n "${NO_COLOR:-}" || ! -t 1 ]]; then
			bash "$SCRIPT_DIR/usage.sh" --compact --no-color || true
		else
			bash "$SCRIPT_DIR/usage.sh" --compact || true
		fi
	fi
	exit 0
fi

has_warn=0
i=0
while [[ $i -lt ${#R_WARN[@]} ]]; do
	if [[ "${R_WARN[$i]}" == "1" ]]; then
		has_warn=1
		break
	fi
	i=$((i + 1))
done

if [[ $has_warn -eq 1 ]]; then
	render_warnings
fi

exit 0
