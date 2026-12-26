#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""NHANES 2011-2018（多周期）× 17 个分析物 × bootstrap（每项 2000 次）：
给「落在 WS/T 区间内比例」的 95% CI，并演示 WS/T 402 验证（随机抽 20 名参考个体）。

输出：docs/nhanes_bootstrap17.json
用法：python scripts/nhanes_bootstrap17.py
"""
import json
import os
import numpy as np
import pandas as pd

os.chdir(os.path.dirname(os.path.abspath(__file__)) + "/..")
CYCLES = {"2011": "G", "2013": "H", "2015": "I", "2017": "J"}
B = 2000
SEED = 20261226
rng = np.random.default_rng(SEED)

# (NHANES 字段, 显示名, 换算系数, WS/T 区间 lo, hi, 来源)
SPEC = [
    ("LBXSKSI", "血清钾", 1.0, 3.5, 5.3, "WS/T 404.3-2012"),
    ("LBXSNASI", "血清钠", 1.0, 137.0, 147.0, "WS/T 404.3-2012"),
    ("LBXSCLSI", "血清氯", 1.0, 99.0, 110.0, "WS/T 404.3-2012"),
    ("LBXSCR", "肌酐", 88.4, 57.0, 97.0, "WS/T 404.5-2015(男20-59)"),
    ("LBXSCA", "总钙", 0.2495, 2.11, 2.52, "WS/T 404.6-2015"),
    ("LBXSPH", "磷", 0.3229, 0.85, 1.51, "WS/T 404.6-2015"),
    ("LBXSCK", "肌酸激酶", 1.0, 50.0, 310.0, "WS/T 404.7-2015(男)"),
    ("LBXSLDSI", "乳酸脱氢酶", 1.0, 120.0, 250.0, "WS/T 404.7-2015"),
    ("LBXSATSI", "ALT", 1.0, 9.0, 50.0, "WS/T 404.1-2012(男)"),
    ("LBXSASSI", "AST", 1.0, 15.0, 40.0, "WS/T 404.1-2012(男)"),
    ("LBXSAPSI", "ALP", 1.0, 45.0, 125.0, "WS/T 404.1-2012(男)"),
    ("LBXSGTSI", "GGT", 1.0, 10.0, 60.0, "WS/T 404.1-2012(男)"),
    ("LBXSTP", "总蛋白", 10.0, 65.0, 85.0, "WS/T 404.2-2012"),
    ("LBXSAL", "白蛋白", 10.0, 40.0, 55.0, "WS/T 404.2-2012"),
    ("LBXSTB", "总胆红素", 17.1, 0.0, 26.0, "WS/T 404.4-2018(男)"),
    ("LBXSUA", "尿酸", 59.48, 150.0, 420.0, "常用参考"),
    ("LBXSBU", "尿素", 1.0 / 2.8, 3.1, 8.0, "WS/T 404.5-2015(男20-59)"),
]


def load():
    frames = []
    for y, suf in CYCLES.items():
        b = pd.read_sas(f"data/BIOPRO_{suf}.xpt")
        d = pd.read_sas(f"data/DEMO_{suf}.xpt")[["SEQN", "RIDAGEYR", "RIAGENDR"]]
        m = b.merge(d, on="SEQN")
        frames.append(m)
    return pd.concat(frames, ignore_index=True)


def main():
    df = load()
    out = {"n_rows": int(len(df)), "B": B, "seed": SEED, "source": "NHANES 2011-2018 (4 cycles)", "analytes": []}
    for col, label, fac, lo, hi, src in SPEC:
        if col not in df.columns:
            continue
        v = (df[col].dropna() * fac).values
        n = len(v)
        inside = ((v >= lo) & (v <= hi)).mean() * 100
        bs = []
        for s in range(0, B, 500):
            k = min(500, B - s)
            idx = rng.integers(0, n, (k, n))
            bs.append(((v[idx] >= lo) & (v[idx] <= hi)).mean(axis=1) * 100)
        bs = np.concatenate(bs)
        ci = [round(float(np.percentile(bs, 2.5)), 2), round(float(np.percentile(bs, 97.5)), 2)]
        # WS/T 402 演示：随机抽 20 名做验证（重复 200 次，看通过率）
        pass20 = 0
        for _ in range(200):
            s = rng.choice(v, 20, replace=False)
            if ((s < lo) | (s > hi)).sum() <= 2:
                pass20 += 1
        out["analytes"].append({
            "label": label, "n": int(n), "inside_pct": round(float(inside), 2), "ci95": ci,
            "standard": src, "ws402_pass_rate_20subjects": round(pass20 / 200 * 100, 1),
        })
        print(f"{label:<6} n={n:<6} inside={inside:5.2f}% CI={ci}  WS/T402 20名通过率={pass20/2:.0f}% ({src})")
    json.dump(out, open("docs/nhanes_bootstrap17.json", "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("written docs/nhanes_bootstrap17.json")


if __name__ == "__main__":
    main()
