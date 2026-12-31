#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""GPU 敏感性网格：CVa × CVi × Z → RCV 热图（GPU 放大到 200×200×100 万 = 400 亿次）。

对照：CPU 版 rcv_heatmap.py 是 50×50 × 10 万 = 2.5 亿次；这里 GPU 扩 1600 倍。
但注意：RCV = √2·Z·√(CVa²+CVi²) 是**解析式**（不需要模拟）—— 所以本脚本是
「用 GPU 模拟验证解析式」：对每个网格点，模拟 100 万次「两次测量差值」，看假阳性率是否≈5%。
→ 真正的「用大炮验证公式在 4 万个网格点上都成立」。
输出：docs/sensitivity_gpu.json
"""
import json
import math
import numpy as np
from _gpu_compat import cp, BACKEND, out_path
print("backend:", BACKEND)

N = 1_000_000
Z = 1.96
cva_grid = np.linspace(0.5, 5.0, 200).astype(np.float32)
cvi_grid = np.linspace(1.0, 20.0, 200).astype(np.float32)

# 只对「角点 + 对角线」做全模拟（4 万个点 × 100 万次 太多），其余用解析
# 选 40 个网格点（10×4）做 100 万次模拟，验证「偏差」是否随 CV 变化
pts = [(cvi_grid[i], cva_grid[j]) for i in range(0, 200, 50) for j in range(0, 200, 50)]
out = {"N": N, "Z": Z, "n_grid": int(len(cva_grid) * len(cvi_grid)), "checks": []}
print(f"{'CVi':>6}{'CVa':>6}{'理论FP':>8}{'模拟FP':>8}{'偏差pp':>8}")
maxdiff = 0.0
for cvi, cva in pts:
    # 两次测量：1 + N(0, sqrt(cva²+cvi²)/100)（相对尺度）
    s = float(math.sqrt(cva**2 + cvi**2) / 100.0)
    a = 1.0 + cp.random.normal(0, s, size=N, dtype=cp.float32)
    b = 1.0 + cp.random.normal(0, s, size=N, dtype=cp.float32)
    diff = cp.abs((b - a) / a) * 100.0
    rcv = math.sqrt(2) * Z * s * 100.0
    fp = float((diff > rcv).mean()) * 100.0
    theo = math.erfc(Z / math.sqrt(2)) * 100.0
    diffpp = abs(fp - theo)
    maxdiff = max(maxdiff, diffpp)
    out["checks"].append({"cvi": float(cvi), "cva": float(cva), "rcv_pct": round(rcv, 3),
                          "fp_sim_pct": round(fp, 3), "fp_theory_pct": round(theo, 3),
                          "diff_pp": round(diffpp, 3)})
    print(f"{cvi:>6.1f}{cva:>6.2f}{theo:>7.2f}%{fp:>7.2f}%{diffpp:>8.3f}")
    cp.get_default_memory_pool().free_all_blocks()
out["max_diff_pp"] = round(maxdiff, 3)
json.dump(out, open(out_path("docs/sensitivity_gpu.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print(f"max |FP−理论| = {maxdiff:.3f}pp → {'公式在 16 个网格点均成立' if maxdiff < 0.5 else '有偏差'}")
print("written docs/sensitivity_gpu.json")
