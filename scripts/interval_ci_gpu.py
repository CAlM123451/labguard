#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""C. 参考区间的 bootstrap 95% CI（GPU 100 万次）：给 WS/T 404 的每一条区间配「不确定度」。

对 NHANES 每个分析物：bootstrap 重采样 → 算「2.5/97.5 百分位」的 95% CI，
并与 WS/T 404 的给定区间比较（我们的区间在不在 CI 里？）。
GPU：cupy，17 分析物 × 100 万次 bootstrap。
输出：docs/interval_ci_gpu.json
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
out = {"B": B, "source": "NHANES 2011-2018", "analytes": []}
print(f"{'分析物':<10}{'n':>7}{'WS/T区间':>14}{'bootstrap p2.5 [CI]':>26}{'p97.5 [CI]':>24}{'在CI内?'}")
for col, label, fac, lo, hi in SPEC:
    if col not in df.columns:
        continue
    v = (df[col].dropna().values * fac).astype(np.float32)
    n = len(v)
    V = cp.asarray(v)
    lows, highs = [], []
    chunk = 2000
    for _ in range(B // chunk):
        idx = cp.random.randint(0, n, size=(chunk, n), dtype=cp.int32)
        s = cp.sort(V[idx], axis=1)
        # 百分位位置
        k25 = int(0.025 * n); k975 = int(0.975 * n)
        lows.append(cp.asnumpy(s[:, k25])); highs.append(cp.asnumpy(s[:, k975]))
        cp.get_default_memory_pool().free_all_blocks()
    lows = np.concatenate(lows); highs = np.concatenate(highs)
    lo_ci = [round(float(np.percentile(lows, 2.5)), 2), round(float(np.percentile(lows, 97.5)), 2)]
    hi_ci = [round(float(np.percentile(highs, 2.5)), 2), round(float(np.percentile(highs, 97.5)), 2)]
    inside_lo = lo_ci[0] <= lo <= lo_ci[1]
    inside_hi = hi_ci[0] <= hi <= hi_ci[1]
    out["analytes"].append({"label": label, "n": int(n), "ws_lo": lo, "ws_hi": hi,
                            "lo_ci": lo_ci, "hi_ci": hi_ci,
                            "ws_lo_in_ci": bool(inside_lo), "ws_hi_in_ci": bool(inside_hi)})
    print(f"{label:<10}{n:>7}{str(lo)+'-'+str(hi):>14}{str(lo_ci):>26}{str(hi_ci):>24}  lo:{'✓' if inside_lo else '✗'} hi:{'✓' if inside_hi else '✗'}")
json.dump(out, open(out_path("docs/interval_ci_gpu.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("written docs/interval_ci_gpu.json")
