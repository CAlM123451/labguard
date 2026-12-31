#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""用 GPU（cupy）校准 TrendScore 的阈值：2e8 次模拟，比较「有趋势」vs「无趋势」的 TrendScore 分布。

问：TrendScore ≥60 是「建议关注」——这个 60 从哪来？没有依据。
本脚本：模拟「稳态（无趋势）」和「有真实漂移（每步 shift）」两组序列的 TrendScore：
  - 无趋势：每次 = set point × (1+N(0,CVi)) × (1+N(0,CVa))  —— TrendScore 应由噪声造成（假阳性）
  - 有趋势：每次逐步漂移（每步 +δ% 的 set point）+ 噪声 —— TrendScore 应高
  统计两组分布、给定阈值下的假阳性率/检出率 → 建议阈值。
输出：docs/trend_calibrate_gpu.json
用法：python scripts/trend_calibrate_gpu.py [N]
"""
import json
import sys
import numpy as np
from _gpu_compat import cp, BACKEND, out_path
print("backend:", BACKEND)

N = int(sys.argv[1]) if len(sys.argv) > 1 else 200_000_000
BATCH = 2_000_000
n_pts = 4  # 序列长度 4（如 4 次复查）
CVi, CVa, Z = 4.8, 1.0, 1.96
rng = np.random.default_rng(20261226)


def trend_score_gpu(series):
    """series: (B, n) cupy array → TrendScore (B,)"""
    B, n = series.shape
    # Mann-Kendall S
    S = cp.zeros(B, dtype=cp.int32)
    for i in range(n):
        for j in range(i + 1, n):
            d = series[:, j] - series[:, i]
            S += cp.sign(d).astype(cp.int32)
    pairs = n * (n - 1) // 2
    M = cp.abs(S).astype(cp.float32) / pairs
    first = series[:, 0]
    change = (series[:, n - 1] - first) / first * 100.0
    denom = Z * float(np.sqrt(CVa ** 2 + CVi ** 2))
    A = cp.minimum(1.0, cp.abs(change) / denom)
    return 100.0 * (0.5 * M + 0.5 * A)


def simulate(drift_shift_pct, n_total):
    """返回 TrendScore 数组（GPU）"""
    out = []
    done = 0
    while done < n_total:
        b = min(BATCH, n_total - done)
        # 每次（每个点的）基础 set point：4.0 * (1 + drift) 的累计漂移
        base = 4.0 * (1.0 + drift_shift_pct / 100.0) ** cp.arange(n_pts, dtype=cp.float32)
        # 噪声：set point × (1+N(0,CVi)) × (1+N(0,CVa))
        noise = (1 + cp.random.normal(0, CVi / 100, size=(b, n_pts), dtype=cp.float32)) * (
            1 + cp.random.normal(0, CVa / 100, size=(b, n_pts), dtype=cp.float32)
        )
        series = base[None, :] * noise
        out.append(trend_score_gpu(series))
        done += b
    return cp.concatenate(out)


res = {}
for name, shift in [("steady(无趋势)", 0.0), ("drift+0.5%/次", 0.5), ("drift+1%/次", 1.0), ("drift+2%/次", 2.0), ("drift+3%/次", 3.0)]:
    ts = simulate(shift, N)
    q = cp.asarray(cp.percentile(ts, [50, 90, 95, 99, 99.9])).get().tolist()
    fp60 = float((ts >= 60).mean().get())
    res[name] = {"median": round(q[0], 1), "p90": round(q[1], 1), "p95": round(q[2], 1),
                 "p99": round(q[3], 1), "p99.9": round(q[4], 1), "pct_ge_60": round(fp60 * 100, 2)}
    print(f"{name:<16} median={q[0]:5.1f} p95={q[2]:5.1f} p99={q[3]:5.1f}  ≥60 占比={fp60*100:6.2f}%")
    del ts
    cp.get_default_memory_pool().free_all_blocks()

out = {"N": N, "n_points": n_pts, "CVi": CVi, "CVa": CVa, "Z": Z, "results": res,
       "note": "GPU(cupy on 4090)校准；阈值 60 的假阳性率见 steady 的 pct_ge_60"}
json.dump(out, open(out_path("docs/trend_calibrate_gpu.json", 2), "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("written docs/trend_calibrate_gpu.json")
