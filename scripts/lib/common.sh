#!/bin/bash
# ──────────────────────────────────────────────────
# common.sh — 脚本共享库：日志、路径、端口、镜像探测、软链
#
# 用法（在脚本顶部）：
#   source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/common.sh"
#
# 本文件只提供函数与变量，不应单独执行。
# 这里不设 set -euo pipefail —— 由调用方决定，避免改变脚本既有语义。
# ──────────────────────────────────────────────────

# ── Colors & logging ────────────────────────────────────────────────────
# 只有 stdout 是终端、且没设 NO_COLOR 时才上色；管道里自动无色。
if [[ -z "${NO_COLOR:-}" && -t 1 ]]; then
	GREEN=$'\033[0;32m'
	YELLOW=$'\033[1;33m'
	RED=$'\033[0;31m'
	NC=$'\033[0m'
else
	GREEN=""
	YELLOW=""
	RED=""
	NC=""
fi

info() { echo -e "${GREEN}[✓]${NC} $*"; }
warn() { echo -e "${YELLOW}[!]${NC} $*" >&2; }
die() {
	echo -e "${RED}[✗]${NC} $*" >&2
	exit 1
}
section() { echo -e "\n${YELLOW}── $* ──${NC}"; }

# ── Paths ───────────────────────────────────────────────────────────────
# 仓库根目录：common.sh 位于 <repo>/scripts/lib/，往上一级就是仓库根。
DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
export DOTFILES_DIR

# ── mihomo 端口（唯一真相源：mihomo/mihomo.env）────────────────────────
mihomo_env_file() { echo "$DOTFILES_DIR/mihomo/mihomo.env"; }

# 载入 mihomo.env（导出 MIHOMO_PORT 等变量）
load_mihomo_env() {
	local env_file
	env_file="$(mihomo_env_file)"
	[[ -f "$env_file" ]] || return 1
	# shellcheck source=/dev/null
	source "$env_file"
	return 0
}

# 取端口：环境变量优先，其次 mihomo.env；都没有则失败。
mihomo_port() {
	if [[ -n "${MIHOMO_PORT:-}" ]]; then
		echo "$MIHOMO_PORT"
	return 0
	fi
	if load_mihomo_env 2>/dev/null && [[ -n "${MIHOMO_PORT:-}" ]]; then
		echo "$MIHOMO_PORT"
		return 0
	fi
	return 1
}

# ── GitHub 镜像 ─────────────────────────────────────────────────────────
# 探测 GitHub 是否直连；不可用时切到 GITHUB_PROXY 镜像，并让 git 把
# https://github.com/ 透明改写到镜像（insteadOf）。
setup_github_mirror() {
	GITHUB_PROXY="${GITHUB_PROXY:-https://ghproxy.net/}"
	export GITHUB_PROXY
	GITHUB_CLONE_BASE="https://github.com"
	GITHUB_RAW_BASE="https://raw.githubusercontent.com"
	if ! curl -fsSI --max-time 8 https://github.com >/dev/null 2>&1; then
		warn "GitHub 直连不可用，改用镜像: $GITHUB_PROXY"
		GITHUB_CLONE_BASE="${GITHUB_PROXY}https://github.com"
		GITHUB_RAW_BASE="${GITHUB_PROXY}https://raw.githubusercontent.com"
		if [[ -z "${GIT_CONFIG_COUNT:-}" ]]; then
			export GIT_CONFIG_COUNT=1
			export GIT_CONFIG_KEY_0="url.${GITHUB_PROXY}https://github.com/.insteadOf"
			export GIT_CONFIG_VALUE_0="https://github.com/"
		fi
	fi
	export GITHUB_CLONE_BASE GITHUB_RAW_BASE
}

# ── Homebrew ────────────────────────────────────────────────────────────
find_brew() {
	local candidate
	if command -v brew >/dev/null 2>&1; then
		command -v brew
	return 0
	fi
	for candidate in /opt/homebrew/bin/brew /usr/local/bin/brew; do
		if [[ -x "$candidate" ]]; then
			echo "$candidate"
			return 0
		fi
	done
	return 1
}

setup_homebrew_env() {
	local brew_path
	brew_path="$(find_brew)" || return 1
	eval "$("$brew_path" shellenv)"
}

# Homebrew 默认官方源；HOMEBREW_MIRROR=1 时切清华 TUNA。
# 默认关闭是因为 TUNA 的 bottle 清单对刚更新的 formula 有同步延迟，
# 开启后个别 brew install 可能报 manifest 找不到。
setup_homebrew_mirror() {
	[[ "${HOMEBREW_MIRROR:-0}" == "1" ]] || return 0
	export HOMEBREW_API_DOMAIN="${HOMEBREW_API_DOMAIN:-https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles/api}"
	export HOMEBREW_BOTTLE_DOMAIN="${HOMEBREW_BOTTLE_DOMAIN:-https://mirrors.tuna.tsinghua.edu.cn/homebrew-bottles}"
	export HOMEBREW_BREW_GIT_REMOTE="${HOMEBREW_BREW_GIT_REMOTE:-https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/brew.git}"
	export HOMEBREW_CORE_GIT_REMOTE="${HOMEBREW_CORE_GIT_REMOTE:-https://mirrors.tuna.tsinghua.edu.cn/git/homebrew/homebrew-core.git}"
}

# ── Symlinks ────────────────────────────────────────────────────────────
# DRY_RUN=1 时只打印「将要做什么」，不碰文件系统。
DRY_RUN="${DRY_RUN:-0}"

# 目录软链：目标已存在且不是软链时拒绝覆盖（用户可能有自己的配置）。
link_dir() {
	local src="$1" dst="$2"
	if [[ ! -d "$src" ]]; then
		warn "Missing source dir: $src, skipping"
		return 1
	fi
	mkdir -p "$(dirname "$dst")"
	if [[ -L "$dst" ]]; then
		if [[ "$(readlink "$dst")" == "$src" ]]; then
			[[ "$DRY_RUN" -eq 1 ]] && info "[dry-run] $dst 已指向 ${src}，无需改动"
			return 0
		fi
		if [[ "$DRY_RUN" -eq 1 ]]; then
			info "[dry-run] $dst 将改指向 $src"
			return 0
		fi
		rm "$dst"
	elif [[ -e "$dst" ]]; then
		warn "$dst exists and is not a symlink, refusing to replace it"
		return 1
	fi
	if [[ "$DRY_RUN" -eq 1 ]]; then
		info "[dry-run] 将创建软链 $dst → $src"
		return 0
	fi
	ln -s "$src" "$dst"
	info "Linked dir  $dst → $src"
}

# 文件软链：目标已存在且不是软链时先备份成 <dst>.bak.<时间戳> 再接管，
# 不丢用户原有内容。
link_file() {
	local src="$1" dst="$2" backup
	if [[ ! -f "$src" ]]; then
		warn "Missing source file: $src, skipping"
		return 1
	fi
	mkdir -p "$(dirname "$dst")"
	if [[ -L "$dst" ]]; then
		if [[ "$(readlink "$dst")" == "$src" ]]; then
			[[ "$DRY_RUN" -eq 1 ]] && info "[dry-run] $dst 已指向 ${src}，无需改动"
			return 0
		fi
		if [[ "$DRY_RUN" -eq 1 ]]; then
			info "[dry-run] $dst 将改指向 $src"
			return 0
		fi
		rm "$dst"
	elif [[ -e "$dst" ]]; then
		if [[ "$DRY_RUN" -eq 1 ]]; then
			info "[dry-run] $dst 是真实文件，将备份后接管为 $src"
			return 0
		fi
		backup="${dst}.bak.$(date +%Y%m%d%H%M%S)"
		mv "$dst" "$backup"
		warn "$dst exists and is not a symlink, backed up to $backup"
	fi
	if [[ "$DRY_RUN" -eq 1 ]]; then
		info "[dry-run] 将创建软链 $dst → $src"
		return 0
	fi
	ln -s "$src" "$dst"
	info "Linked file $dst → $src"
}

# ── 版本钉子 ───────────────────────────────────────────────────────────
# 依赖清单里钉住的版本是「唯一真相源」，安装与更新都从清单读，不再各自写死。

# 从 fish/fish_plugins 取某个插件钉住的 ref（Fisher 语法：owner/repo@ref）
fisher_plugin_ref() {
	local repo="$1" list="${2:-$DOTFILES_DIR/fish/fish_plugins}" line
	[[ -f "$list" ]] || return 1
	line="$(grep -E "^${repo}@" "$list" | head -1)" || true
	[[ -n "$line" ]] || return 1
	echo "${line#*@}"
}

# 从 tmux/tmux.conf 的 @plugin 取某个仓库钉住的 ref（TPM 语法：owner/repo#ref）
tmux_plugin_ref() {
	local repo="$1" conf="${2:-$DOTFILES_DIR/tmux/tmux.conf}" spec
	[[ -f "$conf" ]] || return 1
	spec="$(grep -oE "@plugin '${repo}#[^']+'" "$conf" | head -1)" || true
	[[ -n "$spec" ]] || return 1
	spec="${spec#@plugin \'}"
	spec="${spec%\'}"
	echo "${spec#${repo}#}"
}

# 按钉住的 ref 克隆；ref 是 commit SHA 时 --branch 不认，退化成克隆后 checkout
clone_at_ref() {
	local url="$1" dest="$2" ref="$3"
	if [[ -z "$ref" ]]; then
		git clone "$url" "$dest"
		return
	fi
	if git clone --branch "$ref" --depth 1 "$url" "$dest" 2>/dev/null; then
		return 0
	fi
	if git clone "$url" "$dest" 2>/dev/null &&
		git -C "$dest" fetch --depth 1 origin "$ref" 2>/dev/null &&
		git -C "$dest" checkout --force "$ref" 2>/dev/null; then
		return 0
	fi
	rm -rf "$dest"
	return 1
}
