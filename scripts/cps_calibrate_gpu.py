#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""用 GPU（cupy）校准 CPS 的 A/B/C/D 分级阈值（RD<1 / <2 / <4）。

问题：CPS 的 A（RD<1）/B（<2）/C（<4）/D（≥4）是「拍的」。
本脚本对每个 RD（0.25/0.5/1/1.5/2/3/4/6）在 GPU 上模拟 1e7 次「k 次复查」，
算「至少一次越线」的概率，并与公式 1−(1−Φ̄(RD))^k 对照；
再给出「A/B/C/D 各档实际对应的越线概率区间」→ 校准分级语义。
输出：docs/cps_calibrate_gpu.json
用法：python scripts/cps_calibrate_gpu.py [N]
"""
import json
import math
import sys
from _gpu_compat import cp, BACKEND, out_path
print("backend:", BACKEND)

N = int(sys.argv[1]) if len(sys.argv) > 1 else 10_000_000
BATCH = 2_000_000
RD_LIST = [0.25, 0.5, 1.0, 1.5, 2.0, 3.0, 4.0, 6.0]
KS = [1, 2, 4, 10]


def phi_bar(x):
    return 0.5 * math.erfc(x / math.sqrt(2))


def simulate_rd(rd, k, n):
    """当前值 v=1（标准化），阈值 T=1+rd·s（高侧），s=√(CVa²+CVi²)/100 取 1 → 直接用 s=1 的相对尺度"""
    out = 0
    done = 0
    while done < n:
        b = min(BATCH, n - done)
        xs = 1.0 + cp.random.normal(0, 1.0, size=(b, k), dtype=cp.float32)
        out += int((xs.max(axis=1) > (1.0 + rd)).sum())
        done += b
    return out / n


res = []
print(f"{'RD':>5}{'档':>3}{'k=1 模拟':>10}{'k=1 公式':>10}{'k=4 模拟':>10}{'k=4 公式':>10}{'k=10 模拟':>11}{'k=10 公式':>11}")
for rd in RD_LIST:
    grade = "A" if rd < 1 else ("B" if rd < 2 else ("C" if rd < 4 else "D"))
    row = {"rd": rd, "grade": grade}
    for k in KS:
        sim = simulate_rd(rd, k, N)
        theo = 1.0 - (1.0 - phi_bar(rd)) ** k
        row[f"sim_k{k}"] = round(sim, 5)
        row[f"theo_k{k}"] = round(theo, 5)
    res.append(row)
    print(f"{rd:>5}{grade:>3}{row['sim_k1']*100:>9.2f}%{row['theo_k1']*100:>9.2f}%{row['sim_k4']*100:>9.2f}%{row['theo_k4']*100:>9.2f}%{row['sim_k10']*100:>10.2f}%{row['theo_k10']*100:>10.2f}%")
    cp.get_default_memory_pool().free_all_blocks()

# 档位语义（用公式算边界）
cal = {}
for g, rd_lo, rd_hi in [("A", 0.0, 1.0), ("B", 1.0, 2.0), ("C", 2.0, 4.0), ("D", 4.0, 1e9)]:
    p1_lo = phi_bar(rd_lo) if rd_lo > 0 else 0.5
    p1_hi = phi_bar(rd_hi) if rd_hi < 1e8 else 0.0
    cal[g] = {"rd_range": [rd_lo, rd_hi if rd_hi < 1e8 else None],
              "p_cross_k1_range": [round(p1_hi, 5), round(p1_lo, 5)]}
    print(f"档 {g}: RD∈[{rd_lo},{'∞' if rd_hi >= 1e8 else rd_hi}) → 单次越线概率 ∈ [{p1_hi*100:.3f}%, {p1_lo*100:.2f}%]")

out = {"N": N, "cva": 1.0, "cvi": 4.8, "rows": res, "grade_semantics": cal,
       "note": "GPU(cupy, 4090) 模拟；sim 与公式 1-(1-Φ̄(RD))^k 对照；档位概率由公式给出"}
json.dump(out, open(out_path("docs/cps_calibrate_gpu.json", 2), "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("written docs/cps_calibrate_gpu.json")
