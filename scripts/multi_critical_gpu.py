#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""⑥ 多规则联合暴露率：NHANES 26,673 人里「同时命中 ≥2 条危急规则」的人有多少？
以及「危急值命中数」的分布（0/1/2/3+）—— 这是「MAS」的批判性对照：
  MAS 看「偏离参考区间的程度」；「同时命中多条危急规则」才是更硬的「极度异常」证据。

规则阈值用 labguard 的当前值（血钾 3.0/6.0、钠 120/160、钙 1.5/3.5、肌酐 707、磷 0.3/2.58、
ALT/AST 1000、GGT 500?（无规则不参与）、总蛋白 30/100、白蛋白 20/80、尿酸 900、尿素 1.1/28.6、CK 1000）
GPU：cupy 向量化，26,673 × 14 规则 → 命中矩阵 → 每人的命中数。
输出：docs/multi_critical_gpu.json
"""
import json
import numpy as np
import pandas as pd
from _gpu_compat import cp, BACKEND, out_path
print("backend:", BACKEND)

CYCLES = {"2011": "G", "2013": "H", "2015": "I", "2017": "J"}
# (col, fac, lo, hi) —— 与 labguard critical.mbt 当前阈值一致
RULES = [
    ("LBXSKSI", 1.0, 3.0, 6.0),        # 钾
    ("LBXSNASI", 1.0, 120.0, 160.0),   # 钠
    ("LBXSCA", 0.2495, 1.5, 3.5),      # 钙
    ("LBXSCR", 88.4, None, 707.0),     # 肌酐
    ("LBXSPH", 0.3229, 0.3, 2.58),     # 磷
    ("LBXSATSI", 1.0, None, 1000.0),   # ALT
    ("LBXSASSI", 1.0, None, 1000.0),   # AST
    ("LBXSTP", 10.0, 30.0, 100.0),     # 总蛋白
    ("LBXSAL", 10.0, 20.0, 80.0),      # 白蛋白
    ("LBXSUA", 59.48, None, 900.0),    # 尿酸
    ("LBXSBU", 1.0 / 2.8, 1.1, 28.6),  # 尿素
    ("LBXSCK", 1.0, None, 1000.0),     # CK
]
frames = [pd.read_sas(f"data/BIOPRO_{s}.xpt") for s in CYCLES.values()]
df = pd.concat(frames, ignore_index=True)
n = len(df)
HIT = np.zeros((n, len(RULES)), dtype=bool)
for j, (col, fac, lo, hi) in enumerate(RULES):
    if col not in df.columns:
        continue
    v = (df[col].values * fac).astype(np.float32)
    h = np.zeros(n, dtype=bool)
    if lo is not None:
        h |= v < lo
    if hi is not None:
        h |= v > hi
    HIT[:, j] = h
nh = HIT.sum(axis=1)
print("危急值命中数分布（NHANES 26,673 人）:")
for k in range(0, 4):
    print(f"  {k} 条: {int((nh==k).sum())} ({100*(nh==k).mean():.3f}%)")
print(f"  ≥2 条: {int((nh>=2).sum())} ({100*(nh>=2).mean():.3f}%)")
print(f"  ≥1 条: {int((nh>=1).sum())} ({100*(nh>=1).mean():.3f}%)")
print("  最多:", int(nh.max()), " 命中≥2的人里最多项:", int(nh[nh>=2].max()) if (nh>=2).any() else 0)

# 多规则联合暴露：哪些规则最常「同时」出现？（共现矩阵）
co = (HIT.T.astype(np.int32) @ HIT.astype(np.int32))
names = [r[0] for r in RULES]
pairs = []
for i in range(len(RULES)):
    for j in range(i + 1, len(RULES)):
        if co[i, j] > 0:
            pairs.append({"a": names[i], "b": names[j], "n": int(co[i, j])})
pairs.sort(key=lambda x: -x["n"])
print("最常共现的规则对（top 8）:")
for p in pairs[:8]:
    print(f"  {p['a']} + {p['b']}: {p['n']} 人")

out = {"source": "NHANES 2011-2018", "n": int(n), "rules": len(RULES),
       "hit_distribution": {str(k): {"n": int((nh == k).sum()),
                                     "pct": round(float(100 * (nh == k).mean()), 4)} for k in range(0, 5)},
       "ge2_n": int((nh >= 2).sum()), "ge2_pct": round(float(100 * (nh >= 2).mean()), 4),
       "ge1_pct": round(float(100 * (nh >= 1).mean()), 4),
       "cooccurrence_top": pairs[:10],
       "note": "NHANES 普通人群（不是 ICU）；规则阈值=labbguard 当前值；cot 窗口为同一行数据（同一人同一时点）"}
json.dump(out, open(out_path("docs/multi_critical_gpu.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("written docs/multi_critical_gpu.json")
