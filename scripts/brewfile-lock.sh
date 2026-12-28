#!/bin/bash
# ──────────────────────────────────────────────────
# brewfile-lock.sh — 生成 / 校验 Brewfile 的版本快照
#
# Homebrew 本身不锁版本（brew bundle 不支持写死 formula 版本），
# 所以这里用一份 Brewfile.lock 记录「这台机器实际装的是什么版本」：
#   - 生成：Brewfile.lock 里每行是 <类型> <名字> <版本>
#   - 校验：条目集合必须与 Brewfile 一致（新增依赖忘了刷新锁会被 CI 拦下）
#   - 漂移：doctor 会拿本机版本与锁比对，告诉你环境和记录差在哪
#
# 用法：
#   bash scripts/brewfile-lock.sh            # 生成 / 刷新 Brewfile.lock
#   bash scripts/brewfile-lock.sh --check    # 只校验条目集合是否一致
# ──────────────────────────────────────────────────

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
BREWFILE="$DOTFILES_DIR/Brewfile"
LOCKFILE="$DOTFILES_DIR/Brewfile.lock"

# shellcheck source=scripts/lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

if ! command -v brew >/dev/null 2>&1; then
	die "未找到 brew，请先安装 Homebrew"
fi

# ── 读取 Brewfile 里的条目 ─────────────────────────────────────────────
# 注意：macOS 自带 bash 3.2，没有 mapfile，这里用临时文件代替数组。
WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT
grep -E '^tap "' "$BREWFILE" | sed -E 's/^tap "([^"]+)".*/tap \1/' >"$WORK_DIR/taps"
grep -E '^brew "' "$BREWFILE" | sed -E 's/^brew "([^"]+)".*/formula \1/' >"$WORK_DIR/formulae"
grep -E '^cask "' "$BREWFILE" | sed -E 's/^cask "([^"]+)".*/cask \1/' >"$WORK_DIR/casks"

TAP_COUNT="$(grep -c . "$WORK_DIR/taps" || true)"
FORMULA_COUNT="$(grep -c . "$WORK_DIR/formulae" || true)"
CASK_COUNT="$(grep -c . "$WORK_DIR/casks" || true)"

# ── 取版本 ─────────────────────────────────────────────────────────────
formula_version() {
	local name="$1" out
	out="$(brew list --versions "$name" 2>/dev/null | head -1)" || true
	if [[ -n "$out" ]]; then
		# "name 1.2.3" → "1.2.3"（装了多版本时取最旧的那个作为锁定值）
		echo "${out#* }" | awk '{print $1}'
	else
		echo "-"
	fi
}

cask_version() {
	local name="$1"
	/usr/bin/python3 - "$name" <<'PY' 2>/dev/null || echo "-"
import json
import subprocess
import sys

name = sys.argv[1]
try:
    out = subprocess.run(
        ["brew", "info", "--cask", "--json=v2", name],
        capture_output=True, text=True, check=True,
    ).stdout
    data = json.loads(out)
    casks = data.get("casks") or []
    print(casks[0].get("version", "-") if casks else "-")
except Exception:
    print("-")
PY
}

# ── --check：只比对条目集合 ────────────────────────────────────────────
if [[ "${1:-}" == "--check" ]]; then
	[[ -f "$LOCKFILE" ]] || die "缺少 ${LOCKFILE}（先跑 bash scripts/brewfile-lock.sh 生成）"
	expected_file="$(mktemp)"
	actual_file="$(mktemp)"
	trap 'rm -f "$expected_file" "$actual_file"' EXIT
	cat "$WORK_DIR/taps" "$WORK_DIR/formulae" "$WORK_DIR/casks" | sort >"$expected_file"
	grep -E '^(tap|formula|cask) ' "$LOCKFILE" | awk '{print $1" "$2}' | sort >"$actual_file"
	if diff -q "$expected_file" "$actual_file" >/dev/null; then
		echo "Brewfile.lock 与 Brewfile 条目一致"
	exit 0
	fi
	echo "Brewfile.lock 与 Brewfile 条目不一致：" >&2
	diff "$expected_file" "$actual_file" >&2 || true
	exit 1
fi

# ── 生成 ───────────────────────────────────────────────────────────────
{
	echo "# Brewfile.lock — Homebrew 依赖版本快照"
	echo "#"
	echo "# 由 scripts/brewfile-lock.sh 生成，请勿手改；改动依赖后重新跑一次。"
	echo "# 格式：<tap|formula|cask> <名字> <版本>（版本为 - 表示本机没装）"
	echo "#"
	echo "# Homebrew 不支持锁版本，这份文件的作用是："
	echo "#   1) 让 CI 发现「Brewfile 改了但锁没刷新」"
	echo "#   2) 让 doctor 报告本机与记录之间的版本漂移"
	echo ""
	while IFS= read -r tap; do
		[[ -n "$tap" ]] || continue
		echo "tap ${tap##* } -"
	done <"$WORK_DIR/taps"
	while IFS= read -r entry; do
		[[ -n "$entry" ]] || continue
		name="${entry##* }"
		echo "formula $name $(formula_version "$name")"
	done <"$WORK_DIR/formulae"
	while IFS= read -r entry; do
		[[ -n "$entry" ]] || continue
		name="${entry##* }"
		echo "cask $name $(cask_version "$name")"
	done <"$WORK_DIR/casks"
} >"$LOCKFILE"

info "已生成 ${LOCKFILE}（${FORMULA_COUNT} formula / ${CASK_COUNT} cask / ${TAP_COUNT} tap）"
