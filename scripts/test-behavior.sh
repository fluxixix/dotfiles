#!/bin/bash
# ──────────────────────────────────────────────────
# test-behavior.sh — 行为测试：配置能不能真的被加载
#
# ci-check.sh 管的是「静态对不对」（语法、清单、版本钉没钉），
# 这里管的是「跑起来会不会炸」：fish 配置能不能 source、tmux 配置能不能
# 加载、ssh / git 配置能不能解析、关键配置文件格式对不对、两条路径读到的
# 端口是不是同一个。
#
# 全部在隔离的临时 HOME 里跑，不碰本机真实配置，也不联网。
#
# 用法: bash scripts/test-behavior.sh
# 退出码: 0 = 全过；1 = 有失败项
# ──────────────────────────────────────────────────

set -Eeuo pipefail
IFS=$'\n\t'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

FAILURES=0

ok() { echo -e "${GREEN}[✓]${NC} $*"; }
bad() {
	echo -e "${RED}[✗]${NC} $*" >&2
	FAILURES=$((FAILURES + 1))
}
skip() { echo -e "${YELLOW}[!]${NC} $*"; }

# 隔离的 HOME：软链仓库里的 mihomo 目录，模拟「已部署」的状态
TEST_HOME="$(mktemp -d)"
trap 'rm -rf "$TEST_HOME"' EXIT
mkdir -p "$TEST_HOME/.config"
ln -s "$DOTFILES_DIR/mihomo" "$TEST_HOME/.config/mihomo"

section "Shell / 编辑器配置"

# 1. fish 配置能被加载
if command -v fish >/dev/null 2>&1; then
	if out="$(HOME="$TEST_HOME" fish --no-config -c "source '$DOTFILES_DIR/fish/config.fish'" 2>&1)"; then
		ok "fish/config.fish 可加载"
	else
		bad "fish/config.fish 加载失败："
		printf '%s\n' "$out" | sed 's/^/    /' >&2
	fi
else
	skip "fish 未安装，跳过配置加载测试"
fi

# 2. 每个 fish 函数都能 source（定义期不报错）
if command -v fish >/dev/null 2>&1; then
	fish_bad=0
	for f in "$DOTFILES_DIR"/fish/functions/*.fish; do
		[[ -f "$f" ]] || continue
		if ! out="$(HOME="$TEST_HOME" fish --no-config -c "source '$f'" 2>&1)"; then
			bad "fish 函数加载失败：$(basename "$f")"
			printf '%s\n' "$out" | sed 's/^/    /' >&2
			fish_bad=1
		fi
	done
	[[ "$fish_bad" -eq 0 ]] && ok "fish/functions/*.fish 全部可加载"
fi

# 3. tmux 配置能被加载
#    预置 plugins/tpm 目录，让 tmux.conf 里的「没有就克隆」分支跳过，
#    否则测试会真的去 clone 一份 TPM。
if command -v tmux >/dev/null 2>&1; then
	mkdir -p "$TEST_HOME/.config/tmux/plugins/tpm"
	if out="$(HOME="$TEST_HOME" tmux -L dotfiles-test -f "$DOTFILES_DIR/tmux/tmux.conf" new-session -d -s __test 2>&1)"; then
		HOME="$TEST_HOME" tmux -L dotfiles-test kill-server 2>/dev/null || true
		ok "tmux/tmux.conf 可加载"
	else
		bad "tmux/tmux.conf 加载失败："
		printf '%s\n' "$out" | sed 's/^/    /' >&2
	fi
else
	skip "tmux 未安装，跳过配置加载测试"
fi

section "配置文件格式"

# 4. ssh 配置能被 OpenSSH 解析
if command -v ssh >/dev/null 2>&1; then
	if out="$(ssh -F "$DOTFILES_DIR/ssh/config" -G github.com 2>&1)"; then
		ok "ssh/config 可被 OpenSSH 解析"
	else
		bad "ssh/config 解析失败："
		printf '%s\n' "$out" | sed 's/^/    /' >&2
	fi
else
	skip "ssh 不可用，跳过"
fi

# 5. git 配置能被 git 解析
if command -v git >/dev/null 2>&1; then
	if out="$(git config --file "$DOTFILES_DIR/git/config" --list 2>&1)"; then
		ok "git/config 可被 git 解析"
	else
		bad "git/config 解析失败："
		printf '%s\n' "$out" | sed 's/^/    /' >&2
	fi
fi

# 6. JSON / TOML / YAML 关键文件能解析
if command -v python3 >/dev/null 2>&1; then
	if python3 -c "import json,sys; json.load(open(sys.argv[1]))" "$DOTFILES_DIR/nvim/lazy-lock.json" 2>/dev/null; then
		ok "nvim/lazy-lock.json 是合法 JSON"
	else
		bad "nvim/lazy-lock.json 不是合法 JSON"
	fi
	if python3 -c "import sys; sys.exit(0 if sys.version_info>=(3,11) else 1)" 2>/dev/null; then
		if python3 -c "import sys,tomllib; tomllib.load(open(sys.argv[1],'rb'))" "$DOTFILES_DIR/starship/starship.toml" 2>/dev/null; then
			ok "starship/starship.toml 是合法 TOML"
		else
			bad "starship/starship.toml 不是合法 TOML"
		fi
	else
		skip "python3 < 3.11 没有 tomllib，跳过 TOML 校验"
	fi
fi
if command -v ruby >/dev/null 2>&1; then
	if ruby -ryaml -e 'YAML.load_file(ARGV[0])' "$DOTFILES_DIR/mihomo/config.yaml" >/dev/null 2>&1; then
		ok "mihomo/config.yaml 是合法 YAML"
	else
		bad "mihomo/config.yaml 不是合法 YAML"
	fi
else
	skip "ruby 未安装，跳过 YAML 校验"
fi

section "端口口径（端到端）"

# 7. 三条读端口的路径必须给出同一个值：
#    - mihomo.env（唯一真相源）
#    - fish 的 _mihomo_port
#    - ssh/config 里 ProxyCommand 用的那段 sed
env_port="$(grep -oE '^MIHOMO_PORT=[0-9]+' "$DOTFILES_DIR/mihomo/mihomo.env" | head -1 | cut -d= -f2)"
fish_port=""
if command -v fish >/dev/null 2>&1; then
	fish_port="$(HOME="$TEST_HOME" fish --no-config -c "source '$DOTFILES_DIR/fish/config.fish'; _mihomo_port" 2>/dev/null | head -1)"
fi
ssh_port="$(HOME="$TEST_HOME" sh -c 'p=$(sed -n "s/^MIHOMO_PORT=\([0-9]\{1,\}\).*/\1/p" "$HOME/.config/mihomo/mihomo.env" 2>/dev/null); echo "$p"')"
if [[ -n "$env_port" && "$fish_port" == "$env_port" && "$ssh_port" == "$env_port" ]]; then
	ok "fish / ssh / env 三条路径读到的端口一致（${env_port}）"
else
	bad "端口口径不一致：env=${env_port:-无} fish=${fish_port:-无} ssh=${ssh_port:-无}"
fi

section "汇总"
if [[ "$FAILURES" -eq 0 ]]; then
	echo -e "${GREEN}行为测试全部通过${NC}"
	exit 0
fi
echo -e "${RED}行为测试有 ${FAILURES} 项失败${NC}" >&2
exit 1
