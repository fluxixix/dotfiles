#!/bin/bash
# ──────────────────────────────────────────────────
# doctor.sh — 统一诊断入口：这套配置现在健不健康
#
# 回答一个问题：「我的机器现在跟仓库对得上吗？」逐项检查并给出修复命令，
# 不是只打印一堆信息。检查项分三档：
#   [✓] 正常    [!] 有偏差但不影响使用（给出建议）
#   [✗] 有问题  会影响使用（给出修复命令）
#
# 用法:
#   bash scripts/doctor.sh          # 全部检查
#   bash scripts/doctor.sh --quick  # 跳过慢检查（brew 版本漂移、行为测试）
#
# 退出码: 0 = 没有 [✗]；1 = 有 [✗]
# ──────────────────────────────────────────────────

set -Eeuo pipefail
IFS=$'\n\t'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

ERRORS=0
WARNINGS=0
QUICK=0

if [[ "${1:-}" == "--quick" ]]; then
	QUICK=1
fi

pass() { echo -e "${GREEN}[✓]${NC} $*"; }
warn() {
	echo -e "${YELLOW}[!]${NC} $*"
	WARNINGS=$((WARNINGS + 1))
}
skip() { echo -e "${YELLOW}[!]${NC} $*（已跳过）"; }
fail() {
	echo -e "${RED}[✗]${NC} $*"
	ERRORS=$((ERRORS + 1))
}
hint() { echo -e "    → ${NC}$*"; }

section "部署完整性"

# 1. 清单里的每个目录是否已软链到位
manifest_line="$(grep -E '^for dir in ' "$DOTFILES_DIR/scripts/restore.sh" | head -1 || true)"
manifest_inner="${manifest_line#*in }"
manifest_inner="${manifest_inner%%;*}"
# 注意：脚本顶部把 IFS 收紧成了换行+制表符，这里要按空格切，得显式指定
IFS=' ' read -r -a MANIFEST <<<"$manifest_inner"

missing=0
wrong=0
for name in "${MANIFEST[@]}"; do
	target="$HOME/.config/$name"
	if [[ ! -e "$target" ]]; then
		fail "$name 未部署（~/.config/$name 不存在）"
		missing=$((missing + 1))
	elif [[ ! -L "$target" ]]; then
		fail "$name 部署成了真实目录，不是软链"
		wrong=$((wrong + 1))
	elif [[ "$(readlink "$target")" != "$DOTFILES_DIR/$name" ]]; then
		fail "$name 软链指向不对：$(readlink "$target")"
		wrong=$((wrong + 1))
	fi
done
if [[ "$missing" -eq 0 && "$wrong" -eq 0 ]]; then
	pass "${#MANIFEST[@]} 个配置目录全部软链到位"
else
	hint "跑 bash scripts/restore.sh 重新部署"
fi

# 2. ~/.ssh/config 的所有权
if [[ -L "$HOME/.ssh/config" ]]; then
	pass "~/.ssh/config 由 dotfiles 接管（软链）"
else
	warn "~/.ssh/config 不是软链，仓库里的 ssh/config 模板没生效"
	hint "跑 bash scripts/restore.sh（会先把原文件备份成 .bak.<时间戳>）"
fi

# 3. 密钥文件
for key in github gitee; do
	if [[ -f "$HOME/.ssh/$key" ]]; then
		pass "SSH 密钥 $key 存在"
	else
		warn "SSH 密钥 ~/.ssh/$key 不存在（setup.sh 会生成）"
	fi
done

section "端口与代理"

env_port="$(mihomo_port 2>/dev/null || true)"
if [[ -z "$env_port" ]]; then
	fail "读不到 mihomo 端口（mihomo/mihomo.env 不存在？）"
else
	pass "端口唯一真相源 mihomo.env = ${env_port}"
	cfg_port="$(grep -oE '^mixed-port: [0-9]+' "$DOTFILES_DIR/mihomo/config.yaml" 2>/dev/null | head -1 | awk '{print $2}')"
	git_port="$(grep -oE 'proxy = http://127\.0\.0\.1:[0-9]+' "$DOTFILES_DIR/git/config" 2>/dev/null | head -1 | grep -oE '[0-9]+$')"
	if [[ "$cfg_port" == "$env_port" && "$git_port" == "$env_port" ]]; then
		pass "config.yaml 与 git config 的端口与真相源一致"
	else
	fail "端口口径不一致：env=${env_port} config.yaml=${cfg_port:-无} git config=${git_port:-无}"
		hint "同步 mihomo/config.yaml 的 mixed-port 与 git/config 的 http.proxy"
	fi
	if lsof -nP -iTCP:"$env_port" -sTCP:LISTEN >/dev/null 2>&1; then
		pass "mihomo 正在监听 ${env_port}"
	else
		warn "mihomo 没在监听 ${env_port}（终端可能没走代理）"
		hint "跑 mh 前台启动，或 mhs 做一次链路自检"
	fi
fi

section "工具与依赖"

for tool in brew git fish nvim tmux yazi mihomo btop starship jq; do
	if command -v "$tool" >/dev/null 2>&1; then
		pass "$tool 已安装"
	else
		warn "$tool 没装（Brewfile 里应该有的）"
fi
done

# 依赖是否钉了版本
unpinned=0
while IFS= read -r line; do
	[[ -n "$line" ]] || continue
	case "$line" in
		\#*) continue ;;
	esac
	[[ "$line" == *"@"* ]] || {
		warn "fish_plugins 里 ${line%%@*} 没钉版本"
		unpinned=$((unpinned + 1))
	}
done < <(grep -vE '^\s*(#|$)' "$DOTFILES_DIR/fish/fish_plugins" 2>/dev/null || true)
while IFS= read -r line; do
	[[ -n "$line" ]] || continue
	spec="${line#*@plugin \'}"
	spec="${spec%%\'*}"
	[[ "$spec" == *"#"* ]] || {
		warn "tmux @plugin ${spec} 没钉版本"
		unpinned=$((unpinned + 1))
	}
done < <(grep -E "^set -g @plugin '" "$DOTFILES_DIR/tmux/tmux.conf" 2>/dev/null || true)
[[ "$unpinned" -eq 0 ]] && pass "依赖清单里的插件都钉了版本"

# 本机版本 vs Brewfile.lock
if [[ "$QUICK" -eq 0 && -f "$DOTFILES_DIR/Brewfile.lock" ]]; then
	installed_formulae="$(brew list --versions 2>/dev/null || true)"
	installed_casks="$(brew list --cask --versions 2>/dev/null || true)"
	drift=0
	while read -r kind name version; do
		case "$kind" in
			formula)
				current="$(printf '%s\n' "$installed_formulae" | grep -E "^${name} " | head -1 | awk '{print $2}')"
				;;
			cask)
				current="$(printf '%s\n' "$installed_casks" | grep -E "^${name} " | head -1 | awk '{print $2}')"
				;;
			*) continue ;;
		esac
		[[ "$version" == "-" ]] && continue
		if [[ -z "$current" ]]; then
			warn "${kind} ${name} 锁里是 ${version}，本机没装"
			drift=$((drift + 1))
		elif [[ "$current" != "$version" ]]; then
			warn "${kind} ${name} 版本漂移：锁 ${version} / 本机 ${current}"
			drift=$((drift + 1))
		fi
	done < <(grep -E '^(formula|cask) ' "$DOTFILES_DIR/Brewfile.lock" 2>/dev/null || true)
	if [[ "$drift" -eq 0 ]]; then
	pass "本机 Homebrew 版本与 Brewfile.lock 一致"
	else
		hint "刷新快照：bash scripts/brewfile-lock.sh"
	fi
fi

section "秘密与权限"

secrets_file="$HOME/.config/fish/conf.d/secrets.fish"
if [[ -f "$secrets_file" ]]; then
	mode="$(stat -f '%Lp' "$secrets_file" 2>/dev/null || echo "?")"
	if [[ "$mode" == "600" ]]; then
		pass "secrets.fish 权限 600"
	else
		fail "secrets.fish 权限是 ${mode}，应该是 600"
		hint "chmod 600 ${secrets_file}"
	fi
else
	warn "还没有 ${secrets_file}（restore.sh 会从模板创建）"
fi

if command -v security >/dev/null 2>&1; then
	sub_len="$(security find-generic-password -s mihomo-sub -a "$USER" -w 2>/dev/null | wc -c | tr -d ' ')"
	if [[ "${sub_len:-0}" -gt 10 ]]; then
		pass "钥匙串里有 mihomo 订阅链接"
	else
		warn "钥匙串里没有 mihomo 订阅链接"
		hint "security add-generic-password -s mihomo-sub -a \"$USER\" -w '<订阅链接>' -T /usr/bin/security"
	fi
fi

section "配置可加载"

if [[ "$QUICK" -eq 0 ]]; then
	if bash "$SCRIPT_DIR/test-behavior.sh" >/dev/null 2>&1; then
		pass "行为测试全部通过"
	else
		fail "行为测试有失败项"
		hint "跑 bash scripts/test-behavior.sh 看详情"
fi
else
	skip "已跳过（--quick）"
fi

section "汇总"
if [[ "$ERRORS" -eq 0 ]]; then
	echo -e "${GREEN}没有阻塞问题${NC}（${WARNINGS} 项建议）"
	exit 0
fi
echo -e "${RED}${ERRORS} 项需要处理${NC}（${WARNINGS} 项建议）" >&2
exit 1
