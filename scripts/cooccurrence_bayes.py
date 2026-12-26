#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""异常共现贝叶斯（Co-occurrence Bayes）：P(异常 j | 异常 i)，回答「看到一个异常，
还该检查/关注哪些指标」。

数据：NHANES 2011-2018（26,673 人 × 17 分析物）；异常 = 落在 WS/T 404 区间外（lo..hi）。
方法：对每对 (i,j) 算支持度 supp(i)、置信度 conf(i→j)=P(j|i)、提升度 lift=P(j|i)/P(j)。
输出：docs/cooccurrence_bayes.json
"""
import json
import numpy as np
import pandas as pd

CYCLES = {"2011": "G", "2013": "H", "2015": "I", "2017": "J"}
SPEC = [
    ("LBXSKSI", "血清钾", 1.0, 3.5, 5.3), ("LBXSNASI", "血清钠", 1.0, 137.0, 147.0),
    ("LBXSCLSI", "血清氯", 1.0, 99.0, 110.0), ("LBXSCR", "肌酐", 88.4, 57.0, 97.0),
    ("LBXSCA", "总钙", 0.2495, 2.11, 2.52), ("LBXSPH", "磷", 0.3229, 0.85, 1.51),
    ("LBXSCK", "肌酸激酶", 1.0, 50.0, 310.0), ("LBXSLDSI", "乳酸脱氢酶", 1.0, 120.0, 250.0),
    ("LBXSATSI", "ALT", 1.0, 9.0, 50.0), ("LBXSASSI", "AST", 1.0, 15.0, 40.0),
    ("LBXSAPSI", "ALP", 1.0, 45.0, 125.0), ("LBXSGTSI", "GGT", 1.0, 10.0, 60.0),
    ("LBXSTP", "总蛋白", 10.0, 65.0, 85.0), ("LBXSAL", "白蛋白", 10.0, 40.0, 55.0),
    ("LBXSTB", "总胆红素", 17.1, 0.0, 26.0), ("LBXSUA", "尿酸", 59.48, 150.0, 420.0),
    ("LBXSBU", "尿素", 1.0 / 2.8, 3.1, 8.0),
]
frames = [pd.read_sas(f"data/BIOPRO_{s}.xpt") for s in CYCLES.values()]
df = pd.concat(frames, ignore_index=True)
n = len(df)

names = [x[1] for x in SPEC]
ab = np.zeros((n, len(SPEC)), dtype=bool)
for j, (col, label, fac, lo, hi) in enumerate(SPEC):
    if col not in df.columns:
        continue
    v = (df[col].values * fac)
    v = v[~np.isnan(v)]
    ab[:, j] = (~np.isnan(df[col].values * fac)) & ((df[col].values * fac < lo) | (df[col].values * fac > hi))

supp = ab.mean(axis=0) * 100  # 各分析物"异常"率（%）
print("异常率（%）:", {k: round(float(v), 2) for k, v in zip(names, supp)})

pairs = []
for i in range(len(names)):
    for j in range(len(names)):
        if i == j:
            continue
        pi = ab[:, i].mean()
        pj = ab[:, j].mean()
        if pi == 0 or pj == 0:
            continue
        both = (ab[:, i] & ab[:, j]).mean()
        conf = both / pi * 100
        lift = both / (pi * pj)
        pairs.append({"a": names[i], "b": names[j], "p_a": round(float(pi) * 100, 2),
                      "p_b": round(float(pj) * 100, 2), "conf": round(float(conf), 2),
                      "lift": round(float(lift), 2)})
pairs.sort(key=lambda x: -x["lift"])
print("\nTop 15 共现（按 lift）：")
print(f"{'A(异常)':<10}{'B(异常)':<10}{'P(A)%':>7}{'P(B)%':>7}{'P(B|A)%':>9}{'lift':>7}")
for p in pairs[:15]:
    print(f"{p['a']:<10}{p['b']:<10}{p['p_a']:>7}{p['p_b']:>7}{p['conf']:>9}{p['lift']:>7}")

out = {"n": int(n), "analytes": names, "supp_pct": {k: round(float(v), 2) for k, v in zip(names, supp)},
       "pairs_top": pairs[:30]}
json.dump(out, open("docs/cooccurrence_bayes.json", "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("written docs/cooccurrence_bayes.json")
