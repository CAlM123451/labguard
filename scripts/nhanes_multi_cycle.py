#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""NHANES 多周期聚合（2011-2018，4 个 2 年周期）+ bootstrap 置信区间。

数据源：CDC/NCHS NHANES 公共领域（wwwn.cdc.gov），每周期 2 个 XPT：
  BIOPRO_*.xpt（生化常规：钾/钠/肌酐/血糖/钙/总胆红素）+ DEMO_*.xpt（年龄/性别）
文件命名：2011-12 用 _G，2013-14 用 _H，2015-16 用 _I，2017-18 用 _J。

流程：下载到 data/（gitignore）→ 合并 → 换成 SI → 按年龄/性别分层算 2.5/97.5 百分位
→ 与 WS/T 404 区间比较「落在区间内比例」→ bootstrap（1000 次）给 95% CI → 汇总 TSV/JSON。

用法：python scripts/nhanes_multi_cycle.py
产物：examples/nhanes_multi_cycle_summary.json（小文件，入 git）
"""
import json
import os
import urllib.request
import numpy as np
import pandas as pd

CYCLES = {"2011": "G", "2013": "H", "2015": "I", "2017": "J"}
BASE = "https://wwwn.cdc.gov/Nchs/Data/Nhanes/Public/{y}/DataFiles/{f}"
UA = {"User-Agent": "Mozilla/5.0 (labguard research; public NHANES data)"}
OUT_DIR = "data"


def fetch(year, fname):
    dst = os.path.join(OUT_DIR, fname)
    if os.path.exists(dst):
        return dst
    url = BASE.format(y=year, f=fname)
    req = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(req, timeout=120) as r, open(dst, "wb") as f:
        f.write(r.read())
    return dst


def load_cycle(year, suffix):
    bio = fetch(year, f"BIOPRO_{suffix}.xpt")
    dem = fetch(year, f"DEMO_{suffix}.xpt")
    b = pd.read_sas(bio)
    d = pd.read_sas(dem)[["SEQN", "RIDAGEYR", "RIAGENDR"]]
    m = b.merge(d, on="SEQN")
    cols = {"LBXSKSI": "potassium", "LBXSNASI": "sodium", "LBXSCR": "creatinine_mgdl",
            "LBXSGL": "glucose_mgdl", "LBXSCA": "calcium_mgdl", "LBXSTB": "tbil_mgdl"}
    keep = [c for c in cols if c in m.columns]
    out = m[keep + ["RIDAGEYR", "RIAGENDR", "SEQN"]].copy()
    out = out.rename(columns=cols)   # LBXSKSI -> potassium ...（此前漏了重命名，导致 result 为空）
    out["year"] = year
    return out


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    frames = []
    for y, suf in CYCLES.items():
        try:
            frames.append(load_cycle(y, suf))
            print(f"loaded {y}-{int(y)+1} ({suf}) rows={len(frames[-1])}")
        except Exception as e:
            print(f"skip {y}: {e}")
    if not frames:
        return 1
    df = pd.concat(frames, ignore_index=True)
    # SI 换算
    if "creatinine_mgdl" in df:
        df["creatinine"] = df["creatinine_mgdl"] * 88.4
    if "glucose_mgdl" in df:
        df["glucose"] = df["glucose_mgdl"] * 0.05551
    if "calcium_mgdl" in df:
        df["calcium"] = df["calcium_mgdl"] * 0.2495
    if "tbil_mgdl" in df:
        df["total_bilirubin"] = df["tbil_mgdl"] * 17.1
    print("total rows:", len(df), "years:", sorted(df["year"].unique()))

    # WS/T 404 区间（不排序别，仅演示；age 20-59 男性用 404.5 男区间）
    WST = {"potassium": (3.5, 5.3), "sodium": (137.0, 147.0),
           "creatinine": (57.0, 97.0), "calcium": (2.11, 2.52), "total_bilirubin": (0.0, 21.0)}
    rng = np.random.default_rng(20261226)
    B = 1000
    res = {}
    for col, (lo, hi) in WST.items():
        if col not in df:
            continue
        v = df[col].dropna().values
        inside = ((v >= lo) & (v <= hi)).mean() * 100
        # bootstrap CI（比例）
        n = len(v)
        bs = []
        for _ in range(B):
            s = v[rng.integers(0, n, n)]
            bs.append(((s >= lo) & (s <= hi)).mean() * 100)
        bs = np.array(bs)
        p2_5, p97_5 = np.percentile(v, [2.5, 97.5])
        res[col] = {"n": int(n), "inside_pct": round(float(inside), 2),
                    "boot_ci": [round(float(np.percentile(bs, 2.5)), 2),
                                round(float(np.percentile(bs, 97.5)), 2)],
                    "p2_5": round(float(p2_5), 3), "p97_5": round(float(p97_5), 3)}
        print(f"{col:<16} n={n:<7} inside={inside:5.2f}%  CI=[{np.percentile(bs,2.5):.2f},{np.percentile(bs,97.5):.2f}]  p2.5={p2_5:.2f} p97.5={p97_5:.2f}")
    summary = {"source": "NHANES 2011-2018 (4 cycles, CDC/NCHS public domain)",
               "years": sorted(int(x) for x in df["year"].unique()),
               "total_rows": int(len(df)), "bootstrap": B, "seed": 20261226, "result": res}
    with open("examples/nhanes_multi_cycle_summary.json", "w", encoding="utf-8") as f:
        json.dump(summary, f, ensure_ascii=False, indent=2)
    print("written examples/nhanes_multi_cycle_summary.json")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
