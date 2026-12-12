#!/usr/bin/env python3
"""校验 json5 配置文件：去注释后必须能被 json 解析，且关键字段齐全。"""
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TARGETS = [
    "build-profile.json5",
    "oh-package.json5",
    "hvigor/hvigor-config.json5",
    "AppScope/app.json5",
    "entry/build-profile.json5",
    "entry/oh-package.json5",
    "entry/src/main/module.json5",
    "entry/src/main/resources/base/profile/main_pages.json",
    "entry/src/main/resources/base/element/string.json",
]


def strip_json5(text: str) -> str:
    text = re.sub(r"//.*", "", text)
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
    text = re.sub(r",(\s*[}\]])", r"\1", text)
    return text


def main() -> int:
    bad = 0
    for rel in TARGETS:
        path = os.path.join(ROOT, rel)
        if not os.path.exists(path):
            print(f"MISSING {rel}")
            bad += 1
            continue
        raw = open(path, encoding="utf-8").read()
        try:
            json.loads(strip_json5(raw))
        except Exception as exc:  # noqa: BLE001
            print(f"INVALID {rel}: {exc}")
            bad += 1
        else:
            print(f"ok {rel}")

    module = os.path.join(ROOT, "entry/src/main/module.json5")
    if os.path.exists(module):
        text = strip_json5(open(module, encoding="utf-8").read())
        data = json.loads(text)
        perms = [p.get("name") for p in data.get("module", {}).get("requestPermissions", [])]
        if "ohos.permission.INTERNET" not in perms:
            print("module.json5 缺少 INTERNET 权限")
            bad += 1

    pages = os.path.join(ROOT, "entry/src/main/resources/base/profile/main_pages.json")
    if os.path.exists(pages):
        src = json.loads(strip_json5(open(pages, encoding="utf-8").read()))
        for p in src.get("src", []):
            f = os.path.join(ROOT, "entry/src/main/ets", p + ".ets")
            if not os.path.exists(f):
                print(f"main_pages 指向的页面不存在: {p}")
                bad += 1

    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
