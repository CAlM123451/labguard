#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""B. 大样本 bootstrap：NHANES 2011-2018（26,673 行）→ 落在 WS/T 404 区间内比例，
10,000 次 bootstrap 的 95% CI（比 1000 次更窄更稳）。

输出：docs/bootstrap_big.json + 打印摘要。
用法：python scripts/bootstrap_big.py
"""
import json
import numpy as np

B = 10_000
SEED = 20261226
rng = np.random.default_rng(SEED)

# 与 scripts/nhanes_multi_cycle.py 同一数据源（data/ 下已下载的 8 个 XPT）
import os
os.chdir(os.path.dirname(os.path.abspath(__file__)) + "/..")
import pandas as pd
import urllib.request  # noqa: F401（仅确保 pandas 导入路径正常）

CYCLES = {"2011": "G", "2013": "H", "2015": "I", "2017": "J"}


def load():
    frames = []
    for y, suf in CYCLES.items():
        b = pd.read_sas(f"data/BIOPRO_{suf}.xpt")
        d = pd.read_sas(f"data/DEMO_{suf}.xpt")[["SEQN", "RIDAGEYR", "RIAGENDR"]]
        m = b.merge(d, on="SEQN")
        cols = {"LBXSKSI": "potassium", "LBXSNASI": "sodium", "LBXSCR": "creatinine_mgdl",
                "LBXSGL": "glucose_mgdl", "LBXSCA": "calcium_mgdl", "LBXSTB": "tbil_mgdl"}
        keep = [c for c in cols if c in m.columns]
        o = m[keep].rename(columns=cols)
        o["year"] = y
        frames.append(o)
    df = pd.concat(frames, ignore_index=True)
    if "creatinine_mgdl" in df:
        df["creatinine"] = df["creatinine_mgdl"] * 88.4
    if "glucose_mgdl" in df:
        df["glucose"] = df["glucose_mgdl"] * 0.05551
    if "calcium_mgdl" in df:
        df["calcium"] = df["calcium_mgdl"] * 0.2495
    if "tbil_mgdl" in df:
        df["total_bilirubin"] = df["tbil_mgdl"] * 17.1
    return df


def main():
    df = load()
    WST = {"potassium": (3.5, 5.3), "sodium": (137.0, 147.0),
           "creatinine": (57.0, 97.0), "calcium": (2.11, 2.52), "total_bilirubin": (0.0, 21.0)}
    out = {}
    for col, (lo, hi) in WST.items():
        v = df[col].dropna().values
        n = len(v)
        inside = ((v >= lo) & (v <= hi)).mean() * 100
        # 向量化 bootstrap：一次抽 (B, n) 太大 → 分块
        bs = []
        chunk = 500
        for s in range(0, B, chunk):
            k = min(chunk, B - s)
            idx = rng.integers(0, n, (k, n))
            bs.append(((v[idx] >= lo) & (v[idx] <= hi)).mean(axis=1) * 100)
        bs = np.concatenate(bs)
        out[col] = {
            "n": int(n), "inside_pct": round(float(inside), 3),
            "ci95": [round(float(np.percentile(bs, 2.5)), 3), round(float(np.percentile(bs, 97.5)), 3)],
            "ci95_halfwidth": round(float((np.percentile(bs, 97.5) - np.percentile(bs, 2.5)) / 2), 3),
            "p2_5": round(float(np.percentile(v, 2.5)), 3), "p97_5": round(float(np.percentile(v, 97.5)), 3),
        }
        print(f"{col:<16} n={n:<6} inside={inside:6.2f}%  CI95=[{out[col]['ci95'][0]:.2f}, {out[col]['ci95'][1]:.2f}]  (±{out[col]['ci95_halfwidth']:.2f}pp)  p2.5={out[col]['p2_5']} p97.5={out[col]['p97_5']}")
    # 对比 1000 次（旧）
    old = json.load(open("examples/nhanes_multi_cycle_summary.json", encoding="utf-8"))["result"]
    cmp = []
    for k, v in out.items():
        if k in old:
            w_old = old[k]["boot_ci"][1] - old[k]["boot_ci"][0]
            w_new = v["ci95"][1] - v["ci95"][0]
            cmp.append({"analyte": k, "n_boot": B, "ci_width_1000": round(w_old, 3),
                        "ci_width_10000": round(w_new, 3), "narrower_pct": round((1 - w_new / w_old) * 100, 1)})
            print(f"{k}: CI 宽度 1000次={w_old:.2f} → 10000次={w_new:.2f}（收窄 {cmp[-1]['narrower_pct']}%）")
    json.dump({"source": "NHANES 2011-2018 (4 cycles, 26673 rows)", "B": B, "seed": SEED,
               "result": out, "comparison_vs_1000": cmp},
              open("docs/bootstrap_big.json", "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("written docs/bootstrap_big.json")


if __name__ == "__main__":
    main()
