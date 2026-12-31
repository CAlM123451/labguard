#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""参考区间「样本量要多少」—— GPU 实验：用 NHANES 26,673 人当「总体」，
抽 n 个样本 → 估计参考限 → 看误差/覆盖率/置信区间。

文献：Wellek et al (2014) CCLM, PMID 25029084「参考限的样本量计算」；
      CLSI EP28-A3c「n≥120」的惯例。
做法：对每个 n（20/30/50/80/120/200/400/800/2000）：
  从 NHANES 每个分析物（视为总体）抽 n 个 → 算「2.5%/97.5% 百分位」的估计 →
  重复 B=2000 次 → 看估计的「偏差 / SD / 95%CI 宽度」→ 与「真值（n 很大时的分位）」比较。
GPU：cupy 并行 B 次抽样（(B, n) 的索引）。
输出：docs/sample_size_gpu.json
"""
import json
import numpy as np
import pandas as pd
from _gpu_compat import cp, BACKEND, out_path
print("backend:", BACKEND)

CYCLES = {"2011": "G", "2013": "H", "2015": "I", "2017": "J"}
SPEC = [
    ("LBXSKSI", "血清钾", 1.0), ("LBXSCR", "肌酐", 88.4), ("LBXSCA", "总钙", 0.2495),
    ("LBXSAL", "白蛋白", 10.0), ("LBXSUA", "尿酸", 59.48), ("LBXSGTSI", "GGT", 1.0),
]
NS = [20, 30, 50, 80, 120, 200, 400, 800, 2000]
B = 2000

frames = [pd.read_sas(f"data/BIOPRO_{s}.xpt") for s in CYCLES.values()]
df = pd.concat(frames, ignore_index=True)

out = {"source": "NHANES 2011-2018", "B": B, "ns": NS, "analytes": []}
for col, label, fac in SPEC:
    if col not in df.columns:
        continue
    v = (df[col].dropna().values * fac).astype(np.float32)
    v = v[np.isfinite(v)]
    N = len(v)
    # 真值：n=2000 时 2.5%/97.5% 的百分位（用全体 26,673 的分位当「总体真值」）
    true_lo = float(np.percentile(v, 2.5)); true_hi = float(np.percentile(v, 97.5))
    rows = []
    for n in NS:
        V = cp.asarray(v)
        idx = cp.random.randint(0, N, size=(B, n), dtype=cp.int32)
        s = cp.sort(V[idx], axis=1)                 # 必须排序！
        lo = s[:, int(0.025 * n)].get()
        hi = s[:, int(0.975 * n)].get()
        # 覆盖率：估计区间 [lo, hi] 覆盖「总体」的比例（用全体分位近似）
        # 对每次抽样的 (lo,hi) → 用总体经验 CDF 算覆盖率（这里用 true_lo/true_hi 的秩近似）
        cov = np.array([float(((V >= l) & (V <= h)).mean().get()) for l, h in zip(lo, hi)])
        rows.append({"n": n,
                     "lo_mean": round(float(lo.mean()), 2), "lo_sd": round(float(lo.std()), 2),
                     "hi_mean": round(float(hi.mean()), 2), "hi_sd": round(float(hi.std()), 2),
                     "lo_bias": round(float(lo.mean() - true_lo), 2),
                     "hi_bias": round(float(hi.mean() - true_hi), 2),
                     "coverage_mean": round(float(cov.mean() * 100), 2),
                     "coverage_min": round(float(cov.min() * 100), 2)})
        cp.get_default_memory_pool().free_all_blocks()
    out["analytes"].append({"label": label, "N": int(N), "true_lo": round(true_lo, 2),
                            "true_hi": round(true_hi, 2), "rows": rows})
    print(f"\n== {label}（真值 {true_lo:.2f} – {true_hi:.2f}）==")
    print(f"{'n':>5}{'lo均值':>9}{'lo SD':>7}{'hi均值':>9}{'hi SD':>7}{'lo偏差':>8}{'hi偏差':>8}{'覆盖%':>8}")
    for r in rows:
        print(f"{r['n']:>5}{r['lo_mean']:>9.2f}{r['lo_sd']:>7.2f}{r['hi_mean']:>9.2f}{r['hi_sd']:>7.2f}{r['lo_bias']:>8.2f}{r['hi_bias']:>8.2f}{r['coverage_mean']:>8.2f}")
json.dump(out, open(out_path("docs/sample_size_gpu.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("\nwritten docs/sample_size_gpu.json")
