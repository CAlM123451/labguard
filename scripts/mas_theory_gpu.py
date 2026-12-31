#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""⑤ MAS 的「异常项数 → 分数」理论分布（精确组合 + GPU 模拟）。

理论（精确）：MAS = 100·(1−e^(−Σw))，每项 w=min(z,1)∈[0,1]，危急值项 w×1.5（∈[0,1.5]）。
  - k 个非危急异常项：Σw ≤ k → **MAS_MAX(k) = 100·(1−e^(−k))**
  - k 项中 c 个危急：Σw ≤ k+0.5c → MAS_MAX = 100·(1−e^(−(k+0.5c)))
  - ⇒ 推论：**MAS ≥ 70 ⇒ 至少 2 个异常项**（因为 k=1 非危急最大 63.2 < 70）；或 1 个危急项最大 77.7。
GPU 模拟：假设每项越界 z 的「w」在 [0,1] 均匀（模型），模拟 k=1..5 的 MAS 分布，
  与 NHANES 经验分布（`mas_calibrate_gpu.json`：中位 17.4、P95 75.5）对照。
输出：docs/mas_theory_gpu.json
"""
import json
import math
import numpy as np
from _gpu_compat import cp, BACKEND, out_path
print("backend:", BACKEND)

# ---- 精确组合：MAS_MAX(k, c) ----
def mas_max(k, c):
    return 100.0 * (1.0 - math.exp(-(k + 0.5 * c)))

exact = []
for k in range(1, 7):
    row = {"k": k, "c_range": [0, k], "max_no_crit": round(mas_max(k, 0), 2)}
    row["max_with_c"] = round(mas_max(k, k), 2)
    exact.append(row)
    print(f"k={k}: MAS_MAX(无危急)={row['max_no_crit']:.2f}  MAS_MAX(全危急)={row['max_with_c']:.2f}")

# 推论验证
print("\n推论：MAS≥70 需要几个异常项？")
for k in range(1, 4):
    print(f"  k={k}（非危急）max={mas_max(k,0):.1f} → {'可' if mas_max(k,0)>=70 else '不可能'} ≥70")
print(f"  k=1 + 1 危急（w≤1.5）max={mas_max(1,1):.1f} → 可 ≥70")

# ---- GPU 模拟：w~U(0,1)，k 项 ----
N = 2_000_000
res = {}
for k in range(1, 6):
    ws = cp.random.random(size=(N, k), dtype=cp.float32)   # U(0,1)
    s = ws.sum(axis=1)
    mas = 100.0 * (1.0 - cp.exp(-s))
    q = cp.asarray(cp.percentile(mas, [50, 90, 95, 99])).get().tolist()
    res[k] = {"median": round(q[0], 1), "p90": round(q[1], 1), "p95": round(q[2], 1), "p99": round(q[3], 1)}
    print(f"k={k} 模拟(w~U(0,1)): median={q[0]:5.1f} p90={q[1]:5.1f} p95={q[2]:5.1f} p99={q[3]:5.1f}")
    cp.get_default_memory_pool().free_all_blocks()

# ---- NHANES 经验（对照） ----
emp = {"median": 17.4, "p90": 65.2, "p95": 75.5, "p99": 91.5}
print("\nNHANES 经验（26,673 人）:", emp)

out = {"N": N, "theory": {"formula": "MAS_MAX(k,c)=100*(1-e^{-(k+0.5c)})", "table": exact},
       "inference": "MAS>=70 需要 ≥2 个异常项（或 1 个危急项，max 77.7）",
       "sim_w_uniform": {str(k): v for k, v in res.items()}, "nhanes_empirical": emp,
       "note": "GPU(cupy) 模拟 200 万；w~U(0,1) 是简化模型（真实 w=min(z,1) 非均匀）"}
json.dump(out, open(out_path("docs/mas_theory_gpu.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("written docs/mas_theory_gpu.json")
