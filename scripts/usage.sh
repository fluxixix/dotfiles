#!/bin/bash

# ──────────────────────────────────────────────────
# usage.sh — 把 magpie usage 的统计渲染成带占比条与颜色的表格
#
# 用法: bash scripts/usage.sh [选项] [today|7d|30d|all]
#   --compact   只输出精简小节（给 quota 概览用：总计 + 前 3 个模型）
#   --no-color  不输出颜色（管道里默认就是无色）
#   --days <n>  改为「近 n 天」的窗口
#   --last <d>  改为「最近 d」的窗口（如 24h、90m、1.5 days）
#   -h, --help  显示本帮助
#
# 数据来自 `magpie usage --csv`（本地用量日志，不打网络）。
# ──────────────────────────────────────────────────

set -Eeuo pipefail

export PATH="/opt/homebrew/bin:/usr/local/bin:$HOME/.local/bin:$PATH"

COMPACT=0
OPT_NO_COLOR=0
WINDOW="30d"
WINDOW_LABEL="近 30 天"
WINDOW_ARGS=()

usage_text() {
	cat <<'EOF'
用法: bash scripts/usage.sh [选项] [today|7d|30d|all]

选项:
  --compact   只输出精简小节（总计 + 前 3 个模型）
  --no-color  不输出颜色
  --days <n>  近 n 天
  --last <d>  最近 d（如 24h、90m、1.5 days）
  -h, --help  显示本帮助
EOF
}

while [[ $# -gt 0 ]]; do
	case "$1" in
		--compact) COMPACT=1 ;;
		--no-color) OPT_NO_COLOR=1 ;;
		today | 7d | 30d | all)
			WINDOW="$1"
			case "$1" in
				today) WINDOW_LABEL="今天" ;;
				7d) WINDOW_LABEL="近 7 天" ;;
				30d) WINDOW_LABEL="近 30 天" ;;
				all) WINDOW_LABEL="全部" ;;
			esac
			;;
		--days)
			[[ $# -ge 2 ]] || {
				echo "--days 需要一个数字" >&2
				exit 2
			}
			WINDOW_ARGS=(--days "$2")
			WINDOW_LABEL="近 $2 天"
			shift
			;;
		--last)
			[[ $# -ge 2 ]] || {
				echo "--last 需要一个时长" >&2
				exit 2
			}
			WINDOW_ARGS=(--last "$2")
			WINDOW_LABEL="最近 $2"
			shift
			;;
		-h | --help)
			usage_text
			exit 0
			;;
		*)
			echo "未知参数: $1" >&2
			usage_text >&2
			exit 2
			;;
	esac
	shift
done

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

MAGPIE="$(find_magpie)" || {
	echo "usage: 找不到 magpie" >&2
	exit 1
}

if [[ ${#WINDOW_ARGS[@]} -eq 0 ]]; then
	CSV="$("$MAGPIE" usage --csv "$WINDOW" 2>/dev/null)" || {
		echo "usage: magpie usage 执行失败" >&2
		exit 1
	}
else
	CSV="$("$MAGPIE" usage --csv "${WINDOW_ARGS[@]}" 2>/dev/null)" || {
		echo "usage: magpie usage 执行失败" >&2
		exit 1
	}
fi

COLOR=0
if [[ $OPT_NO_COLOR -eq 0 && -z "${NO_COLOR:-}" && -t 1 ]]; then
	COLOR=1
fi

# CSV 列：1 time / 2 agent / 4 provider / 6 model / 7 served_model /
# 10 input / 11 output / 12 cache_write / 13 cache_read / 14 reasoning /
# 15 cost_usd / 18 status
printf '%s\n' "$CSV" | awk -v color="$COLOR" -v compact="$COMPACT" -v label="$WINDOW_LABEL" '
BEGIN {
	FS = ","
	BW = 16
	RULE = "────────────────────────────────────────────────────────────"
	c_off = ""; c_bold = ""; c_dim = ""; c_cyan = ""; c_yel = ""; c_red = ""
	colored = (color == "1")
	bg_track = ""; bg_tick = ""
	if (color == "1") {
		c_off = "\033[0m"; c_bold = "\033[1m"; c_dim = "\033[2m"
		c_cyan = "\033[36m"; c_yel = "\033[33m"; c_red = "\033[31m"
		# 占比条用背景色块：已用部分青→蓝渐变，空槽暗灰，25/50/75% 处稍亮作刻度
		bg_track = "\033[48;5;238m"; bg_tick = "\033[48;5;245m"
	}
	calls = 0; tin = 0; tout = 0; tcw = 0; tcr = 0; treas = 0; cost = 0; errors = 0
	SPARK = "▁▂▃▄▅▆▇█"
}

function fmt_tokens(n) {
	if (n >= 1000000) return sprintf("%.1fM", n / 1000000)
	if (n >= 100000) return sprintf("%.0fK", n / 1000)
	if (n >= 1000) return sprintf("%.1fK", n / 1000)
	return sprintf("%d", n)
}

function fmt_cost(c) {
	if (c >= 100) return sprintf("$%.0f", c)
	if (c >= 10) return sprintf("$%.1f", c)
	if (c >= 1) return sprintf("$%.2f", c)
	if (c >= 0.01) return sprintf("$%.3f", c)
	if (c > 0) return sprintf("$%.4f", c)
	return "$0"
}

function mix(a, b, t) { return int(a + (b - a) * t + 0.5) }

function grad(p,    r, g, b) {
	r = mix(72, 96, p); g = mix(180, 132, p); b = mix(200, 230, p)
	return sprintf("\033[48;2;%d;%d;%dm", r, g, b)
}

function bar(share,    f, s, i, is_tick) {
	f = int(share * BW + 0.5)
	if (f == 0 && share > 0) f = 1
	if (f < 0) f = 0
	if (f > BW) f = BW
	s = ""
	for (i = 0; i < BW; i++) {
		is_tick = ((i + 1) % 4 == 0 && (i + 1) < BW)
		if (colored) {
			if (i < f) s = s grad((BW > 1 ? i / (BW - 1) : 0)) " "
			else s = s (is_tick ? bg_tick " " : bg_track " ")
		} else if (i < f) {
			s = s "█"
		} else {
			s = s (is_tick ? "│" : "·")
		}
	}
	if (colored) s = s "\033[0m"
	return s
}

function pad(s, w,    n, r) {
	r = s
	n = w - length(s)
	while (n-- > 0) r = r " "
	return r
}

NR == 1 { next }

{
	c = ($15 == "" ? 0 : $15 + 0)
	i = ($10 == "" ? 0 : $10 + 0)
	o = ($11 == "" ? 0 : $11 + 0)
	cw = ($12 == "" ? 0 : $12 + 0)
	cr = ($13 == "" ? 0 : $13 + 0)
	rs = ($14 == "" ? 0 : $14 + 0)

	calls++
	tin += i; tout += o; tcw += cw; tcr += cr; treas += rs; cost += c
	if ($18 != "" && $18 != "200") errors++

	served = ($7 != "" ? $7 : $6)
	m = (($4 != "" || served != "") ? $4 "/" tolower(served) : "(未知模型)")
	mm[m] += c; mt[m] += (i + o); mc[m]++

	a = ($2 != "" ? $2 : "(未知 agent)")
	am[a] += c; at[a] += (i + o); ac[a]++

	d = substr($1, 1, 10)
	if (d ~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/) {
		dm[d] += c; dc[d]++
	}
}

END {
	if (calls == 0) {
		printf "%s暂无用量记录%s\n", c_dim, c_off
		exit
	}

	tokens = tin + tout
	hit = ((tcr + tin) > 0) ? tcr / (tcr + tin) * 100 : 0

	# 模型 / agent 按花费降序，日期按时间升序（插入排序，量很小）
	nm = 0; for (k in mm) { nm++; mk[nm] = k }
	for (i = 2; i <= nm; i++) {
		key = mk[i]; j = i - 1
		while (j >= 1 && mm[mk[j]] < mm[key]) { mk[j + 1] = mk[j]; j-- }
		mk[j + 1] = key
	}
	na = 0; for (k in am) { na++; ak[na] = k }
	for (i = 2; i <= na; i++) {
		key = ak[i]; j = i - 1
		while (j >= 1 && am[ak[j]] < am[key]) { ak[j + 1] = ak[j]; j-- }
		ak[j + 1] = key
	}
	nd = 0; for (k in dm) { nd++; dk[nd] = k }
	for (i = 2; i <= nd; i++) {
		key = dk[i]; j = i - 1
		while (j >= 1 && dk[j] > key) { dk[j + 1] = dk[j]; j-- }
		dk[j + 1] = key
	}

	# 名称列宽随内容伸缩（20–34），避免长模型名撑破对齐
	mw = 20
	for (i = 1; i <= nm; i++) if (length(mk[i]) > mw) mw = length(mk[i])
	if (mw > 34) mw = 34
	aw = 20
	for (i = 1; i <= na; i++) if (length(ak[i]) > aw) aw = length(ak[i])
	if (aw > 34) aw = 34

	if (compact == "1") {
		printf "%s用量%s %s· %s%s   %s%s tokens%s %s·%s %s%d 次%s %s·%s %s≈%s%s %s·%s 缓存命中 %s%.0f%%%s\n",
			c_bold, c_off, c_dim, label, c_off,
			c_bold, fmt_tokens(tokens), c_off, c_dim, c_off,
			c_bold, calls, c_off, c_dim, c_off,
			c_yel, fmt_cost(cost), c_off, c_dim, c_off,
			c_bold, hit, c_off

		shown = (nm < 3 ? nm : 3)
		for (i = 1; i <= shown; i++) {
			k = mk[i]
			share = (cost > 0 ? mm[k] / cost : 0)
			# 行间留空行，否则相邻的背景色条会连成一块
			if (i > 1) printf "\n"
			printf "  %s %s %4s%%  %s%s%s\n",
				pad(k, mw), bar(share), sprintf("%.0f", share * 100),
				c_yel, fmt_cost(mm[k]), c_off
		}
		if (nm > shown) {
			rest = 0
			for (i = shown + 1; i <= nm; i++) rest += mm[mk[i]]
			rshare = (cost > 0 ? rest / cost : 0)
			cnt = nm - shown
			lbl = "其余 " cnt " 个模型"
			# 「其余 N 个模型」的显示宽度 = 12 + N 的位数（5 个汉字 + 2 个空格）
			need = mw - (12 + length(cnt))
			while (need-- > 0) lbl = lbl " "
			printf "\n"
			printf "  %s%s%s %s %4s%%  %s%s%s\n",
				c_dim, lbl, c_off, bar(rshare), sprintf("%.0f", rshare * 100),
				c_yel, fmt_cost(rest), c_off
		}
		exit
	}

	printf "%smagpie 用量%s %s· %s%s\n", c_bold, c_off, c_dim, label, c_off
	printf "%s%s%s\n", c_dim, RULE, c_off
	printf "%s%s tokens%s %s·%s %s%d 次调用%s %s·%s %s≈%s%s",
		c_bold, fmt_tokens(tokens), c_off, c_dim, c_off,
		c_bold, calls, c_off, c_dim, c_off,
		c_yel, fmt_cost(cost), c_off
	if (errors > 0) printf " %s·%s %s%d 次失败%s", c_dim, c_off, c_red, errors, c_off
	printf "\n"
	printf "  %sin%s %s %s·%s %sout%s %s %s·%s %scache read%s %s %s·%s %sreasoning%s %s %s·%s 缓存命中 %s%.0f%%%s\n",
		c_dim, c_off, fmt_tokens(tin), c_dim, c_off,
		c_dim, c_off, fmt_tokens(tout), c_dim, c_off,
		c_dim, c_off, fmt_tokens(tcr), c_dim, c_off,
		c_dim, c_off, fmt_tokens(treas), c_dim, c_off,
		c_bold, hit, c_off

	printf "\n%s模型%s%s（按花费）%s\n", c_bold, c_off, c_dim, c_off
	for (i = 1; i <= nm; i++) {
		k = mk[i]
		share = (cost > 0 ? mm[k] / cost : 0)
		if (i > 1) printf "\n"
		printf "  %s %s %4s%%  %s%8s%s %s%7s%s %s%5d 次%s\n",
			pad(k, mw), bar(share), sprintf("%.0f", share * 100),
			c_yel, fmt_cost(mm[k]), c_off,
			c_dim, fmt_tokens(mt[k]), c_off,
			c_dim, mc[k], c_off
	}

	printf "\n%sAgent%s%s（按花费）%s\n", c_bold, c_off, c_dim, c_off
	for (i = 1; i <= na; i++) {
		k = ak[i]
		share = (cost > 0 ? am[k] / cost : 0)
		if (i > 1) printf "\n"
		printf "  %s %s %4s%%  %s%8s%s %s%7s%s %s%5d 次%s\n",
			pad(k, aw), bar(share), sprintf("%.0f", share * 100),
			c_yel, fmt_cost(am[k]), c_off,
			c_dim, fmt_tokens(at[k]), c_off,
			c_dim, ac[k], c_off
	}

	# 只有一天数据时趋势图没有意义
	if (nd > 1) {
		maxc = 0; maxd = ""
		for (i = 1; i <= nd; i++) if (dm[dk[i]] > maxc) { maxc = dm[dk[i]]; maxd = dk[i] }
		first = (nd > 14 ? nd - 13 : 1)
		line = ""
		for (i = first; i <= nd; i++) {
			lvl = (maxc > 0 ? int(dm[dk[i]] / maxc * 8 + 0.999) : 1)
			if (lvl < 1) lvl = 1
			if (lvl > 8) lvl = 8
			line = line substr(SPARK, lvl, 1)
		}
		printf "\n%s每日花费%s %s（近 %d 天）%s\n", c_bold, c_off, c_dim, nd - first + 1, c_off
		printf "  %s%s%s  %s%s → %s%s   %s最高 %s（%s）%s\n",
			c_cyan, line, c_off,
			c_dim, substr(dk[first], 6), substr(dk[nd], 6), c_off,
			c_dim, fmt_cost(maxc), substr(maxd, 6), c_off
	}
}
'
