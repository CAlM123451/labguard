#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""规则阈值网格搜索（GPU）：在 NHANES 26,673 人上，枚举「阈值」看命中率变化。

问题：40 条危急值规则的阈值是「共识/速查表】抄的——在真实人群里命中率是多少？换个阈值会变多少？
做法：对每条有 NHANES 数据的规则，枚举低/高阈值的网格，算「人群命中率」，
     并对比「共识阈值（当前）的命中率」。
GPU：cupy 向量化（26,673 人 × 阈值网格 → 一次算）。
输出：docs/threshold_grid_gpu.json
"""
import json
import numpy as np
from _gpu_compat import cp, BACKEND, out_path
print("backend:", BACKEND)

# 规则：(id, 显示名, NHANES 列, 换算, 当前低阈, 当前高阈, 低网格, 高网格, 方向说明)
RULES = [
    ("potassium", "血清钾", "LBXSKSI", 1.0, 3.0, 6.0, [2.5, 2.8, 3.0, 3.5], [5.5, 6.0, 6.5]),
    ("sodium", "血清钠", "LBXSNASI", 1.0, 120.0, 160.0, [115, 120, 125, 130], [150, 155, 160, 165]),
    ("calcium", "总钙", "LBXSCA", 0.2495, 1.5, 3.5, [1.5, 1.75, 2.0], [2.75, 3.0, 3.5]),
    ("creatinine", "肌酐", "LBXSCR", 88.4, None, 707.0, [], [450, 530, 650, 707, 900]),
    ("phosphorus", "磷", "LBXSPH", 0.3229, 0.3, 2.58, [0.2, 0.3, 0.4], [2.0, 2.58, 3.0]),
    ("alt", "谷丙转氨酶", "LBXSATSI", 1.0, None, 1000.0, [], [100, 200, 500, 1000, 2000]),
    ("ast", "谷草转氨酶", "LBXSASSI", 1.0, None, 1000.0, [], [100, 200, 500, 1000, 2000]),
    ("ggt", "γ-谷氨酰基转移酶", "LBXSGTSI", 1.0, None, None, [], [100, 200, 300, 500]),
    ("total_protein", "总蛋白", "LBXSTP", 10.0, 30.0, 100.0, [25, 30, 40], [90, 100, 110]),
    ("albumin", "白蛋白", "LBXSAL", 10.0, 20.0, 80.0, [15, 20, 25], [70, 80, 90]),
    ("uric_acid", "尿酸", "LBXSUA", 59.48, None, 900.0, [], [600, 750, 900, 1000]),
    ("urea", "尿素", "LBXSBU", 1.0/2.8, 1.1, 28.6, [0.8, 1.1, 1.5], [20, 28.6, 35]),
    ("ck", "肌酸激酶", "LBXSCK", 1.0, None, 1000.0, [], [500, 1000, 2000]),
    ("ldh", "乳酸脱氢酶", "LBXSLDSI", 1.0, None, None, [], [300, 500, 800]),
]
import pandas as pd

frames = []
for suf in ("G", "H", "I", "J"):
    frames.append(pd.read_sas(f"data/BIOPRO_{suf}.xpt"))
    # DEMO 里没有 WBC/HGB/HCT？先只取 BIOPRO 的列
df = pd.concat(frames, ignore_index=True)

out = {"source": "NHANES 2011-2018", "n": int(len(df)), "rules": []}
print(f"{'规则':<12}{'n':>7}{'当前低/高':>16}{'当前命中':>9}{'低候选(命中率)':>40}{'高候选(命中率)':>40}")
for rid, label, col, fac, lo, hi, lo_grid, hi_grid in RULES:
    if col not in df.columns:
        print(f"{rid:<12} (NHANES 无此列，跳过)")
        continue
    v = (df[col].dropna().values * fac).astype(np.float32)
    V = cp.asarray(v)
    n = len(v)
    cur_hit = 0.0
    if lo is not None:
        cur_hit += float((V < lo).sum().get()) / n
    if hi is not None:
        cur_hit += float((V > hi).sum().get()) / n
    lo_res = [{ "t": t, "rate_pct": round(float((V < t).sum().get()) / n * 100, 4)} for t in lo_grid]
    hi_res = [{ "t": t, "rate_pct": round(float((V > t).sum().get()) / n * 100, 4)} for t in hi_grid]
    out["rules"].append({"id": rid, "label": label, "n": int(n), "lo": lo, "hi": hi,
                         "current_hit_pct": round(cur_hit * 100, 4), "lo_grid": lo_res, "hi_grid": hi_res})
    ls = " ".join(f"{x['t']}:{x['rate_pct']}%" for x in lo_res) or "-"
    hs = " ".join(f"{x['t']}:{x['rate_pct']}%" for x in hi_res) or "-"
    print(f"{label:<12}{n:>7}{str(lo)+'/'+str(hi):>16}{cur_hit*100:>8.2f}%{ls:>40}{hs:>40}")
    cp.get_default_memory_pool().free_all_blocks()
json.dump(out, open(out_path("docs/threshold_grid_gpu.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("written docs/threshold_grid_gpu.json")
