#!/bin/bash

# 校验 Brewfile 中的 formula / cask 是否都能被 Homebrew 解析且来源正常。
# 用法:
#   bash scripts/check-brewfile.sh           只做元数据校验（快，不下载）
#   bash scripts/check-brewfile.sh --fetch   额外执行 brew fetch，实际下载 bottle/cask 验证资源可用
#
# 说明：--fetch 会把文件下载到 Homebrew 缓存（不会安装），请确保磁盘空间充足，
#       并且访问 GitHub Releases 的 cask 可能需要代理/Clash。

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
DOTFILES_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
BREWFILE="$DOTFILES_DIR/Brewfile"

MODE="info"
if [[ "${1:-}" == "--fetch" ]]; then
	MODE="fetch"
elif [[ -n "${1:-}" ]]; then
	echo "用法: bash scripts/check-brewfile.sh [--fetch]" >&2
	exit 2
fi

if ! command -v brew >/dev/null 2>&1; then
	echo "未找到 brew，请先安装 Homebrew" >&2
	exit 1
fi

export BREWFILE MODE
/usr/bin/python3 - <<'PY'
import json
import os
import re
import subprocess
import sys

brewfile = os.environ["BREWFILE"]
mode = os.environ["MODE"]


def brew(args, check=True):
    return subprocess.run(["brew", *args], check=check, text=True, capture_output=True)


def bundle_list(flag):
    out = brew(["bundle", "list", f"--file={brewfile}", flag]).stdout
    return [line.strip() for line in out.splitlines() if line.strip()]


formulae = bundle_list("--formula")
casks = bundle_list("--cask")
taps = bundle_list("--tap")
print(f"Brewfile: {len(formulae)} formulae, {len(casks)} casks, {len(taps)} taps")

# Brewfile 里声明的 tap（含第三方 tap）。brew info 只能解析已 tap 的仓库，
# 所以这里先补上缺失的 tap，并按 Brewfile 的 trusted: true 声明写入信任列表。
declared_taps = re.findall(r'^\s*tap\s+"([^"]+)"', open(brewfile).read(), re.M)
installed_taps = brew(["tap"], check=False).stdout.split()
for tap in declared_taps:
    if tap not in installed_taps:
        print(f"  … 正在 tap {tap}（第三方 tap 未安装）")
        brew(["tap", tap], check=False)
    brew(["trust", "--tap", tap], check=False)

failures = 0


def check(kind, items, flag):
    global failures
    if not items:
        return
    result = brew(["info", "--json=v2", flag, *items], check=False)
    if result.returncode != 0:
        print(f"[✗] brew info failed ({kind}): {result.stderr.strip()[:400]}")
        failures += len(items)
        return
    data = json.loads(result.stdout)
    entries = data.get("formulae" if kind == "formula" else "casks", [])
    if kind == "formula":
        by_name = {e.get("name"): e for e in entries}
        by_name.update({e.get("full_name"): e for e in entries if e.get("full_name")})
    else:
        by_name = {e.get("token"): e for e in entries}
        by_name.update({e.get("full_token"): e for e in entries if e.get("full_token")})

    ok = 0
    for name in items:
        short = name.split("/")[-1]
        entry = by_name.get(name) or by_name.get(short)
        if not entry:
            print(f"  [✗] {kind} not found: {name}")
            failures += 1
            continue
        issues = []
        if entry.get("disabled"):
            issues.append("disabled")
        if entry.get("deprecated"):
            issues.append("deprecated")
        tap = entry.get("tap", "?")
        if kind == "formula":
            if tap != "homebrew/core" and tap not in declared_taps:
                issues.append(f"unexpected tap={tap}")
            if not entry.get("versions", {}).get("stable"):
                issues.append("no stable version")
            bottles = entry.get("bottle", {}).get("stable", {}).get("files", {})
            if tap == "homebrew/core" and not any(k.startswith("arm64_") for k in bottles):
                issues.append("no arm64 bottle")
        else:
            if tap != "homebrew/cask" and tap not in declared_taps:
                issues.append(f"unexpected tap={tap}")
            if not entry.get("url"):
                issues.append("no url")
            if not entry.get("version"):
                issues.append("no version")
        if issues:
            print(f"  [✗] {kind} {name}: {', '.join(issues)}")
            failures += 1
        else:
            ok += 1
    print(f"[{'✓' if ok == len(items) else '!'}] {kind}: {ok}/{len(items)} valid")


check("formula", formulae, "--formula")
check("cask", casks, "--cask")

if failures:
    print(f"\n[✗] validation failed: {failures} issue(s)")
    sys.exit(1)
print("\n[✓] Brewfile metadata validation passed")

if mode == "fetch":
    print("\nFetching formulae (bottles)...")
    r = brew(["fetch", "--formula", *formulae], check=False)
    if r.returncode != 0:
        print(r.stderr.strip()[:1000])
        sys.exit(1)
    print("Fetching casks...")
    r = brew(["fetch", "--cask", *casks], check=False)
    if r.returncode != 0:
        print(r.stderr.strip()[:1000])
        sys.exit(1)
    print("\n[✓] All bottles and cask artifacts fetched successfully")
PY
