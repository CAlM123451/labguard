#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""GPU bootstrap（1,000,000 次）：NHANES 17 分析物「落在 WS/T 区间内比例」的 95% CI。

对照：之前 CPU 版只做了 2000 次 bootstrap；这里在 4090 上用 cupy 做 100 万次 →
CI 的蒙特卡洛误差再降 ~22 倍（√(1e6/2000)）。
输出：docs/bootstrap_gpu.json
"""
import json
import os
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
B = int(os.environ.get("LABGUARD_B", "1000000"))
frames = [pd.read_sas(f"data/BIOPRO_{s}.xpt") for s in CYCLES.values()]
df = pd.concat(frames, ignore_index=True)

out = {"N_bootstrap": B, "source": "NHANES 2011-2018", "analytes": []}
print(f"{'分析物':<10}{'n':>7}{'inside%':>9}{'95% CI (100万次)':>26}{'CI半宽':>8}")
for col, label, fac, lo, hi in SPEC:
    if col not in df.columns:
        continue
    v = (df[col].dropna().values * fac).astype(np.float32)
    n = len(v)
    inside = ((v >= lo) & (v <= hi)).mean() * 100
    # GPU 分块：每块 5 万次 × n 抽样 → 100 万次
    V = cp.asarray(v)
    chunk = 5_000   # 5000×24681 int32 ≈ 0.5GB（显存只有 ~9.7GB 空闲，被用户进程占着 38GB）
    acc = []
    reps = B // chunk
    for _ in range(reps):
        idx = cp.random.randint(0, n, size=(chunk, n), dtype=cp.int32)
        s = V[idx]
        frac = ((s >= lo) & (s <= hi)).mean(axis=1) * 100
        acc.append(frac.get())
        cp.get_default_memory_pool().free_all_blocks()
    bs = np.concatenate(acc)
    ci = [round(float(np.percentile(bs, 2.5)), 3), round(float(np.percentile(bs, 97.5)), 3)]
    hw = round((ci[1] - ci[0]) / 2, 3)
    out["analytes"].append({"label": label, "n": int(n), "inside_pct": round(float(inside), 2),
                            "ci95": ci, "ci_half_width": hw})
    print(f"{label:<10}{n:>7}{inside:>8.2f}%   [{ci[0]:.2f}, {ci[1]:.2f}]   ±{hw:.2f}pp")
    cp.get_default_memory_pool().free_all_blocks()
json.dump(out, open(out_path("docs/bootstrap_gpu.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("written docs/bootstrap_gpu.json")
