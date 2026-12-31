#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""异常共现贝叶斯（GPU 版，cupy）：同 scripts/cooccurrence_bayes.py，但用 4090 做。

GPU 做法：把 26,673 × 17 的 bool 异常矩阵 A 转 int8 → 协方差矩阵 A^T·A（17×17 一次算完）
→ P(A∧B)/P(A) → lift。数据小（264 万个 bool），GPU 只是"走一遍"——CPU 版足够，
但保留 GPU 版以便 4090 空闲时统一跑（避免 CPU 占满）。
输出：docs/cooccurrence_bayes_gpu.json
"""
import json
import numpy as np
import pandas as pd
from _gpu_compat import cp, BACKEND, out_path
print("backend:", BACKEND)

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
A = np.zeros((n, len(SPEC)), dtype=np.int32)
for j, (col, label, fac, lo, hi) in enumerate(SPEC):
    if col in df.columns:
        v = df[col].values * fac
        A[:, j] = ((~np.isnan(v)) & ((v < lo) | (v > hi))).astype(np.int32)

# GPU：A^T·A 一次算完（26,673 × 17 → 17 × 17）
Ag = cp.asarray(A)
co = (Ag.T @ Ag).get().astype(np.float64)     # co[i,j] = 同时异常的人数
sa = A.sum(axis=0).astype(np.float64)         # 各分析物异常人数
pairs = []
for i in range(len(names)):
    for j in range(len(names)):
        if i == j or sa[i] == 0 or sa[j] == 0:
            continue
        conf = co[i, j] / n / (sa[i] / n) * 100.0
        lift = (co[i, j] / n) / ((sa[i] / n) * (sa[j] / n))
        pairs.append({"a": names[i], "b": names[j], "conf": round(float(conf), 2), "lift": round(float(lift), 2)})
pairs.sort(key=lambda x: -x["lift"])
print("Top 5:", pairs[:5])
json.dump({"n": int(n), "pairs_top": pairs[:30]}, open(out_path("docs/cooccurrence_bayes_gpu.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("written docs/cooccurrence_bayes_gpu.json")
