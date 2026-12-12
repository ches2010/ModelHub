#!/usr/bin/env python3
"""魔搭接口自测：确认 App 依赖的端点仍可用。

用法：python tools/probe_api.py [模型ID] [数据集ID]
默认：Qwen/Qwen2.5-0.5B-Instruct 和 modelscope/gsm8k
"""
import json
import sys
import urllib.error
import urllib.request

BASE = "https://www.modelscope.cn/api/v1"
UA = {"User-Agent": "ModelHub-probe/1.0", "Accept": "application/json"}


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None


def call(url, follow=True):
    opener = urllib.request.build_opener() if follow else urllib.request.build_opener(NoRedirect)
    req = urllib.request.Request(url, headers=UA)
    try:
        with opener.open(req, timeout=25) as resp:
            body = resp.read()
            return resp.status, dict(resp.headers), body
    except urllib.error.HTTPError as e:
        return e.code, dict(e.headers), e.read()


def main():
    model = sys.argv[1] if len(sys.argv) > 1 else "Qwen/Qwen2.5-0.5B-Instruct"
    dataset = sys.argv[2] if len(sys.argv) > 2 else "modelscope/gsm8k"
    m_ns, m_name = model.split("/", 1)
    d_ns, d_name = dataset.split("/", 1)

    print("== 模型详情 ==")
    st, _, body = call(f"{BASE}/models/{m_ns}/{m_name}")
    info = json.loads(body).get("Data") or {}
    print(st, info.get("Name"), "license=", info.get("License"), "downloads=", info.get("Downloads"))

    print("== 模型文件树 ==")
    st, _, body = call(f"{BASE}/models/{m_ns}/{m_name}/repo/files?Revision=master&Recursive=True")
    files = (json.loads(body).get("Data") or {}).get("Files") or []
    print(st, "entries:", len(files))
    for f in files[:5]:
        print("   ", f.get("Type"), f.get("Path"), f.get("Size"))

    print("== 模型文件下载（跟随重定向） ==")
    st, hd, body = call(f"{BASE}/models/{m_ns}/{m_name}/repo?Revision=master&FilePath=config.json")
    print(st, hd.get("Content-Type"), hd.get("Content-Length"), body[:40])

    print("== 数据集详情 ==")
    st, _, body = call(f"{BASE}/datasets/{d_ns}/{d_name}")
    print(st, (json.loads(body).get("Data") or {}).get("Name"))

    print("== 数据集目录 ==")
    st, _, body = call(f"{BASE}/datasets/{d_ns}/{d_name}/repo/tree?Revision=master&Root=&PageNumber=1&PageSize=50")
    data = json.loads(body).get("Data") or {}
    print(st, "entries:", len(data.get("Files") or []), "total:", data.get("TotalCount"))

    print("== 数据集搜索（匿名） ==")
    st, _, body = call(f"{BASE}/dolphin/datasets?PageSize=3&PageNumber=1&SortBy=Default&Target=&Query=gsm8k")
    rows = json.loads(body).get("Data") or []
    print(st, [r.get("Namespace", "") + "/" + r.get("Name", "") for r in rows])

    print("== LFS 大文件 302 + Range 支持 ==")
    st, hd, _ = call(f"{BASE}/models/{m_ns}/{m_name}/repo?Revision=master&FilePath=config.json", follow=False)
    print("first hop:", st, "location:", (hd.get("Location") or "")[:60])
    req = urllib.request.Request(
        f"{BASE}/models/{m_ns}/{m_name}/repo?Revision=master&FilePath=config.json",
        headers={**UA, "Range": "bytes=0-15"},
    )
    try:
        with urllib.request.urlopen(req, timeout=25) as resp:
            print("range:", resp.status, resp.headers.get("Content-Range"), resp.headers.get("Accept-Ranges"))
    except urllib.error.HTTPError as e:
        print("range err:", e.code)


if __name__ == "__main__":
    main()
