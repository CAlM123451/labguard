#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""共现网络的置换检验（GPU）：P(B|A) 是否显著高于随机？

对每对 (A,B)：打乱 A 列的标签（置换）B 次 → 得到 P(B|A) 的 null 分布 → p 值。
如果真实 P(B|A) 远高于 null（p < 0.001）→ 共现显著（不是偶然）。
GPU：cupy，每次置换 26,673 × 17 的 int8 矩阵 → 用 A^T·A 一次算全区。
输出：docs/cooccur_permutation_gpu.json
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
B = 1000
rng = np.random.default_rng(20261226)
frames = [pd.read_sas(f"data/BIOPRO_{s}.xpt") for s in CYCLES.values()]
df = pd.concat(frames, ignore_index=True)
n = len(df)
names = [x[1] for x in SPEC]
A = np.zeros((n, len(SPEC)), dtype=np.int8)
for j, (col, label, fac, lo, hi) in enumerate(SPEC):
    if col in df.columns:
        v = df[col].values * fac
        A[:, j] = ((~np.isnan(v)) & ((v < lo) | (v > hi))).astype(np.int8)

Ag = cp.asarray(A.astype(np.int32))
sa = A.sum(axis=0).astype(np.float64)          # 真实异常数
# 真实共现 P(B|A) 矩阵
co_real = (Ag.T @ Ag).get().astype(np.float64)
p_real = co_real / np.maximum(sa[:, None], 1)  # 行归一化 → P(B|A)

# 置换：只对每列独立打乱（保持边缘分布）→ null 的共现
cnt_ge = np.zeros_like(co_real)
for _ in range(B):
    idx = [cp.random.permutation(n) for _ in range(len(names))]
    sh = cp.stack([Ag[idx[j], j] for j in range(len(names))], axis=1)  # 打乱每列
    co_p = (sh.T @ sh).get().astype(np.float64)
    p_p = co_p / np.maximum(sa[:, None], 1)
    cnt_ge += (p_p >= p_real).astype(np.float64)
pvals = (cnt_ge + 1) / (B + 1)

# 输出 lift>=2 的强关联对的 p 值
pairs = []
for i in range(len(names)):
    for j in range(len(names)):
        if i == j or sa[i] == 0:
            continue
        lift = (p_real[i, j] * n) / max(sa[j], 1)
        if lift >= 2.0:
            pairs.append({"a": names[i], "b": names[j], "p_b_given_a": round(float(p_real[i, j] * 100), 2),
                          "lift": round(float(lift), 2), "p_value": round(float(pvals[i, j]), 4)})
pairs.sort(key=lambda x: -x["lift"])
print(f"{'A':<10}{'B':<10}{'P(B|A)%':>9}{'lift':>7}{'p':>8}")
for pr in pairs[:12]:
    print(f"{pr['a']:<10}{pr['b']:<10}{pr['p_b_given_a']:>9}{pr['lift']:>7}{pr['p_value']:>8}")
n_sig = sum(1 for p in pairs if p["p_value"] <= 0.001)  # p 下限 = 1/(B+1)
print(f"\n{len(pairs)} 对强关联（lift≥2）→ 置换检验显著（p≤0.001，即 0/{B} 次更极端）的 {n_sig} 对")
json.dump({"n": int(n), "B": B, "pairs": pairs}, open(out_path("docs/cooccur_permutation_gpu.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("written docs/cooccur_permutation_gpu.json")
