#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""用 NHANES 2011-2018 对 17 个分析物做「分布拟合」→ 推荐参考区间方法（参数/对数正态/非参数）。
数据驱动：直接回答「WS/T 404 的区间该用哪种方法算」。
输出：docs/distfit_nhanes.json
"""
import json
import numpy as np
import pandas as pd

CYCLES = {"2011": "G", "2013": "H", "2015": "I", "2017": "J"}
SPEC = [
    ("LBXSKSI", "血清钾", 1.0), ("LBXSNASI", "血清钠", 1.0), ("LBXSCLSI", "血清氯", 1.0),
    ("LBXSCR", "肌酐", 88.4), ("LBXSCA", "总钙", 0.2495), ("LBXSPH", "磷", 0.3229),
    ("LBXSCK", "肌酸激酶", 1.0), ("LBXSLDSI", "乳酸脱氢酶", 1.0), ("LBXSATSI", "ALT", 1.0),
    ("LBXSASSI", "AST", 1.0), ("LBXSAPSI", "ALP", 1.0), ("LBXSGTSI", "GGT", 1.0),
    ("LBXSTP", "总蛋白", 10.0), ("LBXSAL", "白蛋白", 10.0), ("LBXSTB", "总胆红素", 17.1),
    ("LBXSUA", "尿酸", 59.48), ("LBXSBU", "尿素", 1.0 / 2.8),
]


def fit(xs):
    n = len(xs)
    m = xs.mean()
    sd = xs.std(ddof=1)
    z = (xs - m) / sd
    g1 = (z ** 3).mean()
    g2 = (z ** 4).mean() - 3.0
    jb = n / 6.0 * (g1 * g1 + g2 * g2 / 4.0)
    normal_ok = jb < 5.99
    jb_log = -1.0
    if (xs > 0).all():
        lx = np.log(xs)
        lm, lsd = lx.mean(), lx.std(ddof=1)
        if lsd > 0:
            lz = (lx - lm) / lsd
            jb_log = n / 6.0 * ((lz ** 3).mean() ** 2 + ((lz ** 4).mean() - 3.0) ** 2 / 4.0)
    lognormal_ok = (jb_log >= 0) and (jb_log < 5.99)
    if normal_ok:
        method = "parametric"
    elif g1 > 0.5 and lognormal_ok:
        method = "lognormal"
    else:
        method = "nonparametric"
    return dict(n=int(n), mean=round(float(m), 3), sd=round(float(sd), 3),
                skew=round(float(g1), 3), kurt=round(float(g2), 3), jb=round(float(jb), 2),
                jb_log=round(float(jb_log), 2), normal_ok=bool(normal_ok),
                lognormal_ok=bool(lognormal_ok), method=method)


frames = []
for y, suf in CYCLES.items():
    frames.append(pd.read_sas(f"data/BIOPRO_{suf}.xpt"))
df = pd.concat(frames, ignore_index=True)
out = {"source": "NHANES 2011-2018", "n_rows": int(len(df)), "analytes": []}
print(f"{'分析物':<10}{'n':>7}{'偏度':>7}{'峰度':>7}{'JB':>9}{'JB_log':>9}{'方法':>16}")
for col, label, fac in SPEC:
    if col not in df.columns:
        continue
    xs = (df[col].dropna() * fac).values
    xs = xs[np.isfinite(xs)]
    if len(xs) < 100:
        continue
    r = fit(xs)
    r["label"] = label
    out["analytes"].append(r)
    print(f"{label:<10}{r['n']:>7}{r['skew']:>7.2f}{r['kurt']:>7.2f}{r['jb']:>9.1f}{r['jb_log']:>9.2f}{r['method']:>16}")
json.dump(out, open("docs/distfit_nhanes.json", "w", encoding="utf-8"), ensure_ascii=False, indent=2)
n_p = sum(1 for a in out["analytes"] if a["method"] == "parametric")
n_l = sum(1 for a in out["analytes"] if a["method"] == "lognormal")
n_n = sum(1 for a in out["analytes"] if a["method"] == "nonparametric")
print(f"\n结论：param {n_p} / lognormal {n_l} / nonparametric {n_n}")
print("written docs/distfit_nhanes.json")
