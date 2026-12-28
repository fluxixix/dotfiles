#!/bin/bash

# ──────────────────────────────────────────────────
# purge-opencode-sessions.sh — 删掉 opencode 的本地会话
#
# 背景：magpie 会读 opencode 的本地会话历史（magpie sessions read on opencode）。
# 这些调用没走 magpie 网关，记不到真实供应商，magpie 就统一打成 provider=session-unknown
# （二进制里叫 UnknownProvider，注释是 "groups local session calls without claiming a supplier"），
# 用量表里就会出现 "session-unknown/xxx" 这一行——它不是真的 provider。
#
# 用法: bash scripts/purge-opencode-sessions.sh [选项] [session_id…]
#   （无参数）  预览：列出将被删掉的会话，什么都不改
#   --delete    真删（先备份，再删，再校验）
#   --all       连同 opencode 里其它会话一起删（默认只删 session-unknown 那批）
#   -h, --help  显示本帮助
#
# 删的是 opencode 数据库里的会话本身（消息、附件会级联一起删），
# 所以这些会话的聊天记录也会没了——不可逆，务必先备份。
# 只想让统计里别再出现这一类、又不想丢记录，用：
#   magpie sessions read off opencode
# ──────────────────────────────────────────────────

set -Eeuo pipefail

export PATH="/opt/homebrew/bin:/usr/local/bin:$HOME/.local/bin:$PATH"

DB="${OPENCODE_DB:-${XDG_DATA_HOME:-$HOME/.local/share}/opencode/opencode.db}"
BACKUP_DIR="${OPENCODE_BACKUP_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/opencode/backups}"
DO_DELETE=0
ALL=0
IDS=()

usage() {
	cat <<'EOF'
用法: bash scripts/purge-opencode-sessions.sh [选项] [session_id…]

选项:
  （无参数）  预览将删除哪些会话，不做任何修改
  --delete    备份后删除
  --all       连同 opencode 里其它会话一起删（默认只删 session-unknown 那批）
  -h, --help  显示本帮助

只想去掉统计里的 session-unknown、又不想丢聊天记录：
  magpie sessions read off opencode
EOF
}

while [[ $# -gt 0 ]]; do
	case "$1" in
		--delete) DO_DELETE=1 ;;
		--all) ALL=1 ;;
		-h | --help)
			usage
			exit 0
			;;
		ses_*) IDS+=("$1") ;;
		*)
			echo "未知参数: $1" >&2
			usage >&2
			exit 2
			;;
	esac
	shift
done

command -v sqlite3 >/dev/null 2>&1 || {
	echo "找不到 sqlite3" >&2
	exit 1
}
[[ -f "$DB" ]] || {
	echo "找不到 opencode 数据库: $DB" >&2
	exit 1
}

# 从 magpie 的 CSV 里取 provider=session-unknown 的行对应的 session id
session_unknown_ids() {
	local magpie csv
	magpie="$(command -v magpie || true)"
	[[ -n "$magpie" ]] || return 0
	csv="$("$magpie" usage --csv all 2>/dev/null || true)"
	[[ -n "$csv" ]] || return 0
	printf '%s\n' "$csv" | awk -F, '
		NR > 1 {
			if ($4 != "session-unknown") next
			for (i = 1; i <= NF; i++) if ($i ~ /^ses_/) { print $i; break }
		}'
}

TARGETS=()
if [[ ${#IDS[@]} -gt 0 ]]; then
	TARGETS=("${IDS[@]}")
elif [[ $ALL -eq 1 ]]; then
	while IFS= read -r line; do
		TARGETS+=("$line")
	done < <(sqlite3 "$DB" "select id from session_v2 order by time_created;")
else
	while IFS= read -r line; do
		TARGETS+=("$line")
	done < <(session_unknown_ids | sort -u)
fi

if [[ ${#TARGETS[@]} -eq 0 ]]; then
	echo "没有找到要处理的会话（session-unknown 那批是空的）"
	exit 0
fi

echo "将要处理的会话（opencode 数据库: ${DB}）"
echo
for id in "${TARGETS[@]}"; do
	row="$(sqlite3 -separator ' | ' "$DB" "
		select coalesce(substr(title,1,40),'(无标题)'), directory,
			datetime(time_created/1000,'unixepoch','localtime'),
			tokens_input, tokens_output, tokens_cache_read
		from session_v2 where id='$id';")"
	if [[ -z "$row" ]]; then
		echo "  $id  (数据库里没有这一条)"
		continue
	fi
	echo "  $id  $row"
done
echo

if [[ $DO_DELETE -eq 0 ]]; then
	echo "以上是预览。确认要删就加 --delete（会先备份）。"
	exit 0
fi

# 备份：sqlite .backup 出一份一致的快照（含 WAL 里的数据）
mkdir -p "$BACKUP_DIR"
BAK="$BACKUP_DIR/opencode-$(date +%Y%m%d-%H%M%S).db"
sqlite3 "$DB" ".backup '$BAK'"
echo "已备份: $BAK"

IN_LIST=""
for id in "${TARGETS[@]}"; do
	IN_LIST="$IN_LIST '${id//\'/\'\'}',"
done
IN_LIST="${IN_LIST%,}"

sqlite3 "$DB" "
	PRAGMA foreign_keys = ON;
	BEGIN;
	DELETE FROM session_v2 WHERE id IN ($IN_LIST);
	COMMIT;
	VACUUM;
"

left="$(sqlite3 "$DB" "select count(*) from session_v2 where id in ($IN_LIST);")"
echo "删除完成，这批里还剩 $left 条"

if command -v magpie >/dev/null 2>&1; then
	still="$(magpie usage --csv all 2>/dev/null | awk -F, 'NR>1 && $4=="session-unknown"' | wc -l | tr -d ' ')"
	echo "magpie 用量里剩下的 session-unknown 行: $still"
fi
