#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""年龄连续参考区间（GPU）：NHANES 26,673 人，按年龄拟合「均值+SD 随年龄变化」的连续参考区间。

问题：WS/T 404 给的是「18-130 岁一个区间」；但儿童→成人→老年，很多指标是连续变化的
（e.g. 肌酐、碱性磷酸酶、尿酸）。本脚本用「局部加权回归（LOESS 式）」在 GPU 上算
**每个年龄点**的参考区间（mean ± 1.96·SD），并对照 WS/T 的固定区间。

做法（GPU）：对每个年龄点 a（1..79），权重 w = exp(-(age-a)²/(2·h²))，
加权均值和加权 SD；h=5 岁。→ 得到 continuous reference interval 的曲线。
输出：docs/age_interval_gpu.json
"""
import json
import numpy as np
import pandas as pd
from _gpu_compat import cp, BACKEND, out_path
print("backend:", BACKEND)

CYCLES = {"2011": "G", "2013": "H", "2015": "I", "2017": "J"}
SPEC = [
    ("LBXSCR", "肌酐", 88.4, 57.0, 97.0), ("LBXSPH", "磷", 0.3229, 0.85, 1.51),
    ("LBXSCK", "肌酸激酶", 1.0, 50.0, 310.0), ("LBXSGTSI", "GGT", 1.0, 10.0, 60.0),
    ("LBXSAL", "白蛋白", 10.0, 40.0, 55.0), ("LBXSUA", "尿酸", 59.48, 150.0, 420.0),
]
AGES = np.arange(1, 80, 1.0)   # 1..79
H = 5.0
Z = 1.96

frames = []
for suf in CYCLES.values():
    b = pd.read_sas(f"data/BIOPRO_{suf}.xpt")
    d = pd.read_sas(f"data/DEMO_{suf}.xpt")[["SEQN", "RIDAGEYR", "RIAGENDR"]]
    frames.append(b.merge(d, on="SEQN"))
df = pd.concat(frames, ignore_index=True)

out = {"source": "NHANES 2011-2018", "n": int(len(df)), "h": H, "z": Z, "ages": AGES.tolist(), "curves": []}
for col, label, fac, ws_lo, ws_hi in SPEC:
    if col not in df.columns:
        continue
    sub = df[[col, "RIDAGEYR"]].dropna()
    v = (sub[col].values * fac).astype(np.float32)
    age = sub["RIDAGEYR"].values.astype(np.float32)
    V = cp.asarray(v)
    A = cp.asarray(age)
    lows, mids, highs, ns = [], [], [], []
    for a in AGES:
        w = cp.exp(-((A - float(a)) ** 2) / (2 * H * H)).astype(cp.float32)
        sw = w.sum()
        if float(sw.get()) < 10:
            lows.append(None); mids.append(None); highs.append(None); ns.append(0)
            continue
        mu = (w * V).sum() / sw
        var = (w * (V - mu) ** 2).sum() / sw
        sd = cp.sqrt(var)
        mids.append(round(float(mu.get()), 2))
        lows.append(round(float((mu - Z * sd).get()), 2))
        highs.append(round(float((mu + Z * sd).get()), 2))
        ns.append(int((w > 0.1).get().sum().item()))
        cp.get_default_memory_pool().free_all_blocks()
    out["curves"].append({"label": label, "ws": [ws_lo, ws_hi], "lo": lows, "mid": mids, "hi": highs, "n": ns})
    print(f"\n== {label} (WS/T {ws_lo}-{ws_hi}) ==")
    for i in (1, 5, 10, 20, 30, 50, 70):
        idx = i - 1
        print(f"  age {i:>2}: lo={lows[idx]} mid={mids[idx]} hi={highs[idx]} n≈{ns[idx]}")
json.dump(out, open(out_path("docs/age_interval_gpu.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("written docs/age_interval_gpu.json")
