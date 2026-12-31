#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""用 GPU（cupy）在 NHANES 26,673 人上算 MAS → 校准「MAS 多少分算高」。

MAS（labguard 定义）：每项越界 z → w=min(z,1)（危急命中×1.5）→ MAS=100·(1−e^(−Σw))
本脚本：GPU 向量化算每个人的 MAS（17 分析物），看分布（P90/P95/P99）、
       以及「异常项个数」与 MAS 的关系 → 给出「MAS 分档/阈值」建议。
输出：docs/mas_calibrate_gpu.json
"""
import json
import sys
import numpy as np
from _gpu_compat import cp, BACKEND, out_path
print("backend:", BACKEND)

import os
_IN = "docs/_nhanes_mas_input.npz" if os.path.exists("docs/_nhanes_mas_input.npz") else "_nhanes_mas_input.npz"
d = np.load(_IN, allow_pickle=True)
vals = d["vals"]; lo = d["lo"]; hi = d["hi"]; names = d["names"]
# GPU
V = cp.asarray(vals); LO = cp.asarray(lo); HI = cp.asarray(hi)
n, k = V.shape
# 越界 z：低 (lo−v)/max(lo,1)；高 (v−hi)/max(hi,1)
lo_safe = cp.maximum(LO, 1.0); hi_safe = cp.maximum(HI, 1.0)
z_lo = cp.where(V < LO, (LO - V) / lo_safe, 0.0)
z_hi = cp.where(V > HI, (V - HI) / hi_safe, 0.0)
z = z_lo + z_hi
z = cp.where(cp.isnan(V), 0.0, z)
w = cp.minimum(z, 1.0)
ws = w.sum(axis=1)
mas = 100.0 * (1.0 - cp.exp(-ws))
n_ab = (z > 0).sum(axis=1)

mas_np = cp.asnumpy(mas); nab_np = cp.asnumpy(n_ab)
q = np.percentile(mas_np, [50, 75, 90, 95, 99, 99.9])
print("NHANES 26,673 人 MAS 分布：")
print("  median=%.1f  P75=%.1f  P90=%.1f  P95=%.1f  P99=%.1f  P99.9=%.1f" % tuple(q))
for thr in (5, 10, 20, 30, 50, 70, 90):
    print(f"  MAS ≥ {thr:<3}: {100*(mas_np>=thr).mean():5.2f}%")
# 异常项个数分布
print("异常项个数（0/1/2/3+）：", [int(((nab_np==i)).sum()) for i in (0,1,2)], int((nab_np>=3).sum()))
# 按「异常项数」看 MAS 中位
for cnt in (1, 2, 3):
    m = mas_np[nab_np == cnt]
    if len(m): print(f"  n_abnormal={cnt}: n={len(m)} MAS median={np.median(m):.1f}")
out = {"n": int(n), "analytes": int(k),
       "mas_percentiles": {k2: round(float(v), 1) for k2, v in zip("median p75 p90 p95 p99 p99.9".split(), q)},
       "pct_by_threshold": {str(t): round(float(100*(mas_np>=t).mean()), 2) for t in (5,10,20,30,50,70,90)},
       "median_by_n_abnormal": {str(c): round(float(np.median(mas_np[nab_np==c])), 1) for c in (1,2,3) if (nab_np==c).any()},
       "note": "GPU(cupy, 4090)；NHANES 2011-2018 17 分析物 × 26,673 人；区间=WS/T 404(按男 20-59 近似)"}
json.dump(out, open(out_path("docs/mas_calibrate_gpu.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("written docs/mas_calibrate_gpu.json")
