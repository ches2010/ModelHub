#!/usr/bin/env python3
"""轻量静态检查：括号配平、相对 import 是否存在、UI 是否绕过设计令牌。

在 CI 里作为快速护栏；真正的编译由 hvigor 完成。
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ETS_ROOT = os.path.join(ROOT, "entry", "src", "main", "ets")

errors = []


def strip_comments(src: str) -> str:
    """去注释前先抹掉字符串字面量，避免 URL 里的 // 被误判为注释。"""
    src = re.sub(r"'(?:\\.|[^'\\])*'", "''", src)
    src = re.sub(r'"(?:\\.|[^"\\])*"', '""', src)
    src = re.sub(r"//.*", "", src)
    return re.sub(r"/\*.*?\*/", "", src, flags=re.S)


def check_file(path: str) -> None:
    with open(path, encoding="utf-8") as fh:
        src = fh.read()
    body = strip_comments(src)
    name = os.path.relpath(path, ROOT)
    for left, right in [("{", "}"), ("(", ")"), ("[", "]")]:
        if body.count(left) != body.count(right):
            errors.append(f"{name}: 括号不配平 {left}{right} {body.count(left)}/{body.count(right)}")
    for m in re.finditer(r"from '(\.[^']+)'", src):
        target = os.path.normpath(os.path.join(os.path.dirname(path), m.group(1))) + ".ets"
        if not os.path.exists(target):
            errors.append(f"{name}: import 不存在 -> {m.group(1)}")
    if "Const.COLOR_" in src:
        errors.append(f"{name}: 使用了已废弃的 Const.COLOR_*，请改用 common/Design 的 Tok")


def main() -> int:
    files = []
    for base, _dirs, names in os.walk(ETS_ROOT):
        for n in names:
            if n.endswith(".ets"):
                files.append(os.path.join(base, n))
    if not files:
        print("未找到 .ets 文件")
        return 1
    for f in sorted(files):
        check_file(f)
    print(f"checked {len(files)} .ets files")
    if errors:
        print("\n".join(" - " + e for e in errors))
        return 1
    print("OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
