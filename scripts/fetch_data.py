# -*- coding: utf-8 -*-
"""下载 UCI Online Retail II 数据集（电商交易公开数据，用于复购分析项目）。"""
import urllib.request, os, sys, socket

OUT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "data")
os.makedirs(OUT_DIR, exist_ok=True)

CANDIDATES = [
    "https://archive.ics.uci.edu/static/public/502/online+retail+ii.zip",
    "https://archive.ics.uci.edu/ml/machine-learning-databases/00352/Online%20Retail.xlsx",
]

socket.setdefaulttimeout(60)

for url in CANDIDATES:
    name = url.split("/")[-1].replace("%20", "_")
    if "%20" in url:
        name = "Online_Retail.xlsx"
    dest = os.path.join(OUT_DIR, name)
    if os.path.exists(dest) and os.path.getsize(dest) > 1_000_000:
        print("already:", dest, os.path.getsize(dest))
        sys.exit(0)
    print("try:", url, flush=True)
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
        with urllib.request.urlopen(req, timeout=120) as r, open(dest, "wb") as f:
            total = int(r.headers.get("Content-Length") or 0)
            done = 0
            while True:
                chunk = r.read(65536)
                if not chunk:
                    break
                f.write(chunk)
                done += len(chunk)
                if total and done % (5 * 1024 * 1024) < 65536:
                    print(f"  {done/1048576:.1f}/{total/1048576:.1f} MB", flush=True)
        print("saved:", dest, os.path.getsize(dest), flush=True)
        sys.exit(0)
    except Exception as e:
        print("failed:", type(e).__name__, e, flush=True)

print("ALL_FAILED")
sys.exit(1)
