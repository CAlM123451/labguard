#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""A. 多规则联合调参：同时枚举「几条规则的阈值组合」，看「联合命中率」怎么变。

对比「单规则阈值网格」（THRESHOLD_GRID.md）—— 单条规则各调各的；
这里做「**联合**」：同时选 K（钾）/ Na（钠）/ Cr（肌酐）三条规则的阈值（各 3 档）→ 3×3×3=27 种组合，
在 NHANES 26,673 人上算「至少命中 1 条的人比例」→ 找「联合命中率最小 / 变化最大」的配置。
输出：docs/joint_tuning.json
"""
import json
import itertools
import numpy as np
import pandas as pd
import cupy as cp

CYCLES = {"2011": "G", "2013": "H", "2015": "I", "2017": "J"}
frames = [pd.read_sas(f"data/BIOPRO_{s}.xpt") for s in CYCLES.values()]
df = pd.concat(frames, ignore_index=True)
n = len(df)
# 三条规则的候选阈值（lo, hi）；lo/hi 为 None 表示该方向不设阈值
K = [3.0, 2.8, 3.5]          # 钾低阈
Na = [(120, 160), (125, 160), (130, 165)]   # 钠 (lo, hi)
Cr = [707, 650, 900]          # 肌酐高阈

vK = cp.asarray((df["LBXSKSI"].values * 1.0).astype(np.float32))
vNa = cp.asarray((df["LBXSNASI"].values * 1.0).astype(np.float32))
vCr = cp.asarray((df["LBXSCR"].values * 88.4).astype(np.float32))

res = []
for k_lo, (na_lo, na_hi), cr_hi in itertools.product(K, Na, Cr):
    hit = (vK < k_lo) | (vNa < na_lo) | (vNa > na_hi) | (vCr > cr_hi)
    rate = float(hit.mean().get()) * 100
    res.append({"k_lo": k_lo, "na_lo": na_lo, "na_hi": na_hi, "cr_hi": cr_hi,
                "joint_hit_pct": round(rate, 4)})
    cp.get_default_memory_pool().free_all_blocks()

res.sort(key=lambda x: x["joint_hit_pct"])
print(f"27 种组合：联合命中率 min={res[0]['joint_hit_pct']}%  max={res[-1]['joint_hit_pct']}%")
print("最松（命中最少）的 3 组:")
for r in res[:3]:
    print(f"  K<{r['k_lo']} Na {r['na_lo']}-{r['na_hi']} Cr>{r['cr_hi']} → {r['joint_hit_pct']}%")
print("最紧（命中最多）的 3 组:")
for r in res[-3:]:
    print(f"  K<{r['k_lo']} Na {r['na_lo']}-{r['na_hi']} Cr>{r['cr_hi']} → {r['joint_hit_pct']}%")
print(f"最大/最小 倍数：{res[-1]['joint_hit_pct']/max(res[0]['joint_hit_pct'],1e-9):.1f}×")
json.dump({"n": int(n), "combos": len(res), "results": res,
           "min": res[0], "max": res[-1]}, open("docs/joint_tuning.json", "w", encoding="utf-8"),
          ensure_ascii=False, indent=2)
print("written docs/joint_tuning.json")
