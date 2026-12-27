#!/usr/bin/env python3
"""把 ss:// / vmess:// 订阅转换成 mihomo(Clash) 的 `proxies:` YAML。

用法:
    sub2clash.py URL                 抓取订阅后输出到 stdout
    sub2clash.py FILE                转换已下载的订阅文件
    sub2clash.py -o out.yaml URL     写入文件（父目录自动创建，权限 600）
    curl -sL -H 'User-Agent: clash.meta' URL | sub2clash.py -o out.yaml

订阅地址含账号凭证，不要写进脚本，也不要把生成的 YAML 提交到 git。
"""

import argparse
import base64
import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request

UA = "clash.meta"
TIMEOUT = 30


class Skip(Exception):
    """单个节点无法转换。"""


def b64(s, strict=False):
    """解码 base64，兼容 URL-safe 字母表并补齐 padding。"""
    s = "".join(s.split()).replace("-", "+").replace("_", "/")
    s += "=" * (-len(s) % 4)
    return base64.b64decode(s, validate=strict)


def q(s):
    """按 YAML 双引号标量输出字符串。"""
    return json.dumps(s, ensure_ascii=False)


def as_int(v, default):
    try:
        return int(v)
    except (TypeError, ValueError):
        return default


def split_hostport(hp):
    hp = hp.strip()
    if hp.startswith("["):
        host, _, rest = hp[1:].partition("]")
        if not rest.startswith(":"):
            raise Skip("端口缺失")
        port = rest[1:]
    else:
        host, sep, port = hp.rpartition(":")
        if not sep:
            raise Skip("端口缺失")
        if ":" in host:
            raise Skip("IPv6 地址需要方括号")
    if not host:
        raise Skip("服务器为空")
    try:
        return host, int(port)
    except ValueError:
        raise Skip("端口不是数字: %s" % port)


def parse_ss(u):
    body, _, frag = u[len("ss://"):].partition("#")
    name = urllib.parse.unquote(frag)
    query = ""
    if "?" in body:
        body, _, query = body.partition("?")
    if "@" in body:
        # SIP002: base64(method:password)@host:port
        userinfo, _, hostport = body.rpartition("@")
        try:
            cred = b64(userinfo, strict=True).decode("utf-8")
        except Exception:
            cred = urllib.parse.unquote(userinfo)
    else:
        # 传统形式: 整段 base64(method:password@host:port)
        try:
            decoded = b64(body).decode("utf-8")
        except Exception:
            raise Skip("主体不是 base64")
        if "@" not in decoded:
            raise Skip("缺少 @")
        cred, _, hostport = decoded.rpartition("@")
    method, sep, password = cred.partition(":")
    if not sep or not method or not password:
        raise Skip("缺少 cipher 或 password")
    if query and "plugin" in urllib.parse.parse_qs(query):
        raise Skip("带 plugin，不转换")
    host, port = split_hostport(hostport)
    return {
        "name": name or "%s:%d" % (host, port),
        "type": "ss",
        "server": host,
        "port": port,
        "cipher": method,
        "password": password,
        "udp": True,
    }


def parse_vmess(u):
    try:
        o = json.loads(b64(u[len("vmess://"):]).decode("utf-8"))
    except Exception as e:
        raise Skip("不是 base64 JSON: %s" % e)
    if not isinstance(o, dict):
        raise Skip("JSON 不是对象")
    for key in ("add", "port", "id"):
        if not o.get(key):
            raise Skip("缺少字段 %s" % key)
    try:
        port = int(o["port"])
    except (TypeError, ValueError):
        raise Skip("端口不是数字: %s" % o["port"])
    server = o["add"]
    p = {
        "name": o.get("ps") or "%s:%d" % (server, port),
        "type": "vmess",
        "server": server,
        "port": port,
        "uuid": o["id"],
        "alterId": as_int(o.get("aid"), 0),
        "cipher": o.get("scy") or "auto",
        "udp": True,
    }
    net = (o.get("net") or "tcp").lower()
    tls = (o.get("tls") or "").lower()
    if tls == "tls":
        p["tls"] = True
        if o.get("sni"):
            p["servername"] = o["sni"]
        if o.get("fp"):
            p["client-fingerprint"] = o["fp"]
    if net == "tcp":
        return p
    if net == "ws":
        opts = {"path": o.get("path") or "/"}
        if o.get("host"):
            opts["headers"] = {"Host": o["host"]}
        p["network"] = "ws"
        p["ws-opts"] = opts
        return p
    if net == "grpc":
        p["network"] = "grpc"
        p["grpc-opts"] = {"grpc-service-name": (o.get("path") or "").lstrip("/")}
        return p
    if net == "h2":
        if tls != "tls":
            raise Skip("h2 需要 tls")
        opts = {"path": o.get("path") or "/"}
        if o.get("host"):
            opts["host"] = [o["host"]]
        p["network"] = "h2"
        p["h2-opts"] = opts
        return p
    raise Skip("不支持的传输层: %s" % net)


PARSERS = {"ss": parse_ss, "vmess": parse_vmess}


def decode_body(raw):
    """订阅可能是明文 URI，也可能整体 base64。"""
    text = raw.strip()
    if not text:
        raise SystemExit("订阅内容为空")
    if "://" in text.split("\n", 1)[0]:
        return text
    try:
        return b64(text).decode("utf-8", "replace")
    except Exception:
        return text


def convert(text):
    proxies, skipped, taken = [], [], set()
    renamed = 0
    for line in text.splitlines():
        line = line.strip()
        if not line or "://" not in line:
            continue  # STATUS= / REMARKS= 之类的元信息
        scheme = line.split("://", 1)[0].lower()
        parser = PARSERS.get(scheme)
        if parser is None:
            skipped.append("不支持的协议 %s" % scheme)
            continue
        try:
            p = parser(line)
        except Skip as e:
            skipped.append("%s: %s" % (scheme, e))
            continue
        name, i = p["name"], 1
        while name in taken:
            i += 1
            name = "%s (%d)" % (p["name"], i)
        if name != p["name"]:
            renamed += 1
            p["name"] = name
        taken.add(name)
        proxies.append(p)
    return proxies, skipped, renamed


def scalar(v):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, int):
        return str(v)
    if isinstance(v, dict):
        return "{}"
    if isinstance(v, list):
        return "[]"
    if v is None:
        return "null"
    return q(str(v))


def emit_map(d, ind):
    pad = " " * ind
    out = []
    for k, v in d.items():
        if isinstance(v, dict) and v:
            out.append("%s%s:" % (pad, k))
            out.extend(emit_map(v, ind + 2))
        elif isinstance(v, list) and v:
            out.append("%s%s:" % (pad, k))
            out.extend(emit_seq(v, ind + 2))
        else:
            out.append("%s%s: %s" % (pad, k, scalar(v)))
    return out


def emit_seq(seq, ind):
    pad = " " * ind
    out = []
    for item in seq:
        if isinstance(item, dict) and item:
            lines = emit_map(item, ind + 2)
        elif isinstance(item, list) and item:
            lines = emit_seq(item, ind + 2)
        else:
            out.append("%s- %s" % (pad, scalar(item)))
            continue
        lines[0] = pad + "- " + lines[0][ind + 2:]
        out.extend(lines)
    return out


def dump(proxies):
    return "\n".join(["proxies:"] + emit_seq(proxies, 2)) + "\n"


def fetch(url, ua, timeout):
    req = urllib.request.Request(url, headers={"User-Agent": ua})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            return r.read().decode("utf-8", "replace")
    except urllib.error.HTTPError as e:
        raise SystemExit("订阅请求失败: HTTP %d" % e.code)
    except urllib.error.URLError as e:
        raise SystemExit("订阅请求失败: %s" % e.reason)
    except OSError as e:
        raise SystemExit("订阅请求失败: %s" % e)


def write_out(path, text):
    path = os.path.abspath(os.path.expanduser(path))
    parent = os.path.dirname(path)
    if parent:
        os.makedirs(parent, exist_ok=True)
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        f.write(text)
    os.chmod(tmp, 0o600)
    os.replace(tmp, path)


def main():
    ap = argparse.ArgumentParser(description="把 ss/vmess 订阅转换为 mihomo proxies YAML")
    ap.add_argument("source", nargs="?", help="订阅 URL 或本地文件；省略则读 stdin")
    ap.add_argument("-o", "--output", help="写入文件（父目录自动创建，权限 600）")
    ap.add_argument("--ua", default=UA, help="请求订阅用的 User-Agent（默认 %s）" % UA)
    ap.add_argument("--timeout", type=float, default=TIMEOUT, help="请求超时秒数（默认 %d）" % TIMEOUT)
    args = ap.parse_args()

    if args.source is None:
        raw = sys.stdin.read()
    elif args.source.startswith(("http://", "https://")):
        raw = fetch(args.source, args.ua, args.timeout)
    else:
        with open(args.source, "r", encoding="utf-8", errors="replace") as f:
            raw = f.read()

    proxies, skipped, renamed = convert(decode_body(raw))
    if not proxies:
        print("没有转换出任何节点", file=sys.stderr)
        for s in skipped:
            print("  跳过: %s" % s, file=sys.stderr)
        return 1

    text = dump(proxies)
    if args.output:
        write_out(args.output, text)
    else:
        sys.stdout.write(text)

    print(
        "converted=%d skipped=%d renamed=%d" % (len(proxies), len(skipped), renamed),
        file=sys.stderr,
    )
    for s in skipped[:10]:
        print("  跳过: %s" % s, file=sys.stderr)
    if len(skipped) > 10:
        print("  ... 另有 %d 条" % (len(skipped) - 10), file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
