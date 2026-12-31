#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Harrell-Davis 分位数 vs 传统次序统计量 —— GPU 模拟：HD 能不能让「更小的 n」达到同样精度？

上一轮（sample_size_gpu.py）用「直接取次序统计量」发现：n=20 覆盖率只有 90.8~92.6%；
n=120 才 94.5~95.6%。本脚本问：**用 Harrell-Davis（全次序统计量加权）→ n 能否更小？**
做法：对每个 n（20..2000）× 2000 次抽样：算 HD 的 2.5%/97.5% 与「次序统计量」两个版本，
     比较它们的 SD 与覆盖率（覆盖总体真值的比例）。
GPU：cupy 做 (B, n) 索引 + sort；HD 权重用 scipy 的 beta 分布算（CPU，缓存）。
输出：docs/hd_vs_order_gpu.json
"""
import json
import numpy as np
import pandas as pd
from _gpu_compat import cp, BACKEND, out_path
print("backend:", BACKEND)
from scipy import stats

CYCLES = {"2011": "G", "2013": "H", "2015": "I", "2017": "J"}
SPEC = [
    ("LBXSKSI", "血清钾", 1.0), ("LBXSCR", "肌酐", 88.4),
    ("LBXSAL", "白蛋白", 10.0), ("LBXSUA", "尿酸", 59.48),
]
NS = [20, 40, 60, 80, 120, 200]
B = 2000

def hd_weights(n, p):
    """Harrell-Davis 权重（n 个次序统计量 → 权重 w_i）；用 beta CDF 差分。"""
    a = p * (n + 1); b = (1 - p) * (n + 1)
    edges = np.arange(0, n + 1) / n
    cdf = stats.beta.cdf(edges, a, b)
    return cdf[1:] - cdf[:-1]

frames = [pd.read_sas(f"data/BIOPRO_{s}.xpt") for s in CYCLES.values()]
df = pd.concat(frames, ignore_index=True)

out = {"source": "NHANES 2011-2018", "B": B, "analytes": []}
for col, label, fac in SPEC:
    if col not in df.columns:
        continue
    v = (df[col].dropna().values * fac).astype(np.float32)
    v = v[np.isfinite(v)]
    N = len(v)
    true_lo = float(np.percentile(v, 2.5)); true_hi = float(np.percentile(v, 97.5))
    rows = []
    for n in NS:
        V = cp.asarray(v)
        idx = cp.random.randint(0, N, size=(B, n), dtype=cp.int32)
        s = cp.sort(V[idx], axis=1)                     # (B, n) 排序
        lo_ord = s[:, max(0, int(0.025 * n))].get()
        hi_ord = s[:, min(n - 1, int(0.975 * n))].get()
        wlo = cp.asarray(hd_weights(n, 0.025).astype(np.float32))
        whi = cp.asarray(hd_weights(n, 0.975).astype(np.float32))
        lo_hd = (s * wlo[None, :]).sum(axis=1).get()
        hi_hd = (s * whi[None, :]).sum(axis=1).get()
        cov_hd = np.mean([((V >= l) & (V <= h)).mean().get() for l, h in zip(lo_hd, hi_hd)]) * 100
        cov_ord = np.mean([((V >= l) & (V <= h)).mean().get() for l, h in zip(lo_ord, hi_ord)]) * 100
        rows.append({"n": n,
                     "hd_lo_sd": round(float(lo_hd.std()), 2), "hd_hi_sd": round(float(hi_hd.std()), 2),
                     "ord_lo_sd": round(float(lo_ord.std()), 2), "ord_hi_sd": round(float(hi_ord.std()), 2),
                     "hd_cov": round(float(cov_hd), 2), "ord_cov": round(float(cov_ord), 2)})
        cp.get_default_memory_pool().free_all_blocks()
    out["analytes"].append({"label": label, "N": int(N),
                            "true": [round(true_lo, 2), round(true_hi, 2)], "rows": rows})
    print(f"\n== {label}（真值 {true_lo:.2f}-{true_hi:.2f}）==")
    print(f"{'n':>5}{'HD_loSD':>9}{'序_loSD':>9}{'HD_hiSD':>9}{'序_hiSD':>9}{'HD覆盖':>8}{'序覆盖':>8}")
    for r in rows:
        print(f"{r['n']:>5}{r['hd_lo_sd']:>9.2f}{r['ord_lo_sd']:>9.2f}{r['hd_hi_sd']:>9.2f}{r['ord_hi_sd']:>9.2f}{r['hd_cov']:>8.2f}{r['ord_cov']:>8.2f}")
json.dump(out, open(out_path("docs/hd_vs_order_gpu.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("\nwritten docs/hd_vs_order_gpu.json")
