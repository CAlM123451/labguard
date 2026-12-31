#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""可复现下载 NHANES 公共数据（CDC/NCHS，公共领域）到 data/（已 gitignore）。

用法：python scripts/download_nhanes.py            # 2011-2018 四个周期
列出文件：python scripts/download_nhanes.py --list

数据源：https://wwwn.cdc.gov/Nchs/Data/Nhanes/Public/{年}/DataFiles/{文件}
每个周期需要：BIOPRO_{G/H/I/J}.xpt + DEMO_{G/H/I/J}.xpt + CBC_{G/H/I/J}.xpt（血常规）
"""
import os
import sys
import urllib.request

CYCLES = {"2011": "G", "2013": "H", "2015": "I", "2017": "J"}
BASE = "https://wwwn.cdc.gov/Nchs/Data/Nhanes/Public/{y}/DataFiles/{f}"
UA = {"User-Agent": "Mozilla/5.0 (labguard research; NHANES public data)"}


def files():
    for y, s in CYCLES.items():
        yield y, f"BIOPRO_{s}.xpt"
        yield y, f"DEMO_{s}.xpt"
        yield y, f"CBC_{s}.xpt"


def main():
    os.makedirs("data", exist_ok=True)
    if "--list" in sys.argv:
        for y, f in files():
            print(f"{y}\t{f}")
        return 0
    ok = 0
    for y, f in files():
        dst = os.path.join("data", f)
        if os.path.exists(dst):
            print(f"skip (exists) {f}")
            ok += 1
            continue
        try:
            req = urllib.request.Request(BASE.format(y=y, f=f), headers=UA)
            with urllib.request.urlopen(req, timeout=120) as r, open(dst, "wb") as o:
                o.write(r.read())
            print(f"ok {f} ({os.path.getsize(dst)} bytes)")
            ok += 1
        except Exception as e:
            print(f"FAIL {f}: {e}")
    print(f"{ok}/{len(list(files()))} files ready in data/")
    return 0 if ok == len(list(files())) else 1


if __name__ == "__main__":
    raise SystemExit(main())
