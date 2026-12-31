#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""LMS 法（Cole 1992, Stat Med, PMID 1518992）—— 站在巨人肩膀上。

模型：Box-Cox 偏态正态（LMS: L=偏度、M=中位、S=变异系数）
   Z = ((X/M)^L − 1) / (L·S)          （Z ~ N(0,1)）
   X_p = M·(1 + L·S·Z_p)^(1/L)         （还原到第 p 百分位）
   对数似然： Σ [ log φ(Z) + (L−1)·log(X/M) − log S − log M ]
GPU：对 L 网格（−2..2, 401 个）× 全部观测一次算似然 → 取最大似然的 L，再得 M/S。
对照：上轮「正态 BPRI」（均值±1.96SD）会在右偏指标（GGT）上算出**负下限**；
LMS 用 Box-Cox 变换修正偏态 → 下界为正。
输出：docs/lms_gpu.json
"""
import json, math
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
AGE_BINS = [(1, 17, "儿童<18"), (18, 39, "青年18-39"), (40, 59, "中年40-59"), (60, 80, "老年60+")]
L_GRID = np.linspace(-2.0, 2.0, 401).astype(np.float32)   # 偏度参数 L 的搜索网格
Z95 = 1.959963984540054  # 标准正态 97.5 分位
SQRT2PI = math.sqrt(2.0 * math.pi)

frames = []
for suf in CYCLES.values():
    b = pd.read_sas(f"data/BIOPRO_{suf}.xpt")
    d = pd.read_sas(f"data/DEMO_{suf}.xpt")[["SEQN", "RIDAGEYR", "RIAGENDR"]]
    frames.append(b.merge(d, on="SEQN"))
df = pd.concat(frames, ignore_index=True)
print("rows:", len(df))

def fit_lms_gpu(x_np):
    """GPU 上对 L 网格做最大似然，返回 (L, M, S, 下界, 上界)。"""
    X = cp.asarray(x_np.astype(np.float64))
    n = X.shape[0]
    M = float(cp.median(X).get())
    logM = math.log(M)
    LG = cp.asarray(L_GRID.astype(np.float64))
    # w_l = ((X/M)^L - 1)/L  → shape (401, n)
    ratio = (X / M)[None, :]                        # (1, n)
    pow_l = cp.power(ratio, LG[:, None])            # (401, n)
    with np.errstate(divide="ignore", invalid="ignore"):
        w = cp.where(cp.abs(LG)[:, None] < 1e-12, cp.log(ratio), (pow_l - 1.0) / LG[:, None])
    S = cp.sqrt(cp.mean(w * w, axis=1))             # 使 w/S 方差=1 → S = sd(w)（近似，均值 0）
    S = cp.maximum(S, 1e-9)
    Z = w / S[:, None]
    # log φ(Z) = -0.5·log(2π) - Z²/2  （Z 方差 1 → Z² 均值 1；ll ≈ n·(-0.5log2π - 0.5)）
    ll = (-0.5 * cp.log(2 * math.pi) - 0.5 * Z * Z).sum(axis=1) \
         + (LG - 1.0) * n * (cp.log(X / M)).mean() \
         - n * cp.log(S) - n * logM
    ll = cp.asarray(ll)
    best = int(cp.argmax(ll).get())
    L, Sbest = float(LG[best].get()), float(S[best].get())
    lo = M * (1.0 + L * Sbest * (-Z95)) ** (1.0 / L) if abs(L) > 1e-9 else M * math.exp(-Z95 * Sbest)
    hi = M * (1.0 + L * Sbest * (Z95)) ** (1.0 / L) if abs(L) > 1e-9 else M * math.exp(Z95 * Sbest)
    return L, M, Sbest, float(lo), float(hi), float(ll[best].get())

out = {"source": "NHANES 2011-2018", "method": "LMS (Cole 1992, PMID 1518992)", "L_grid": [float(L_GRID[0]), float(L_GRID[-1]), len(L_GRID)],
       "analytes": []}
print(f"{'分析物':<6}{'亚群':<9}{'n':>6}{'L':>7}{'M(中位)':>9}{'S':>7}{'2.5%':>9}{'97.5%':>9}")
for col, label, fac, ws_lo, ws_hi in SPEC:
    if col not in df.columns:
        continue
    sub = df[[col, "RIDAGEYR", "RIAGENDR"]].dropna()
    v = (sub[col].values * fac).astype(np.float32)
    age = sub["RIDAGEYR"].values; sex = sub["RIAGENDR"].values
    strata = []
    for lo, hi, name in AGE_BINS:
        for sx, sxname in ((1, "男"), (2, "女")):
            g = v[(age >= lo) & (age <= hi) & (sex == sx)]
            if len(g) < 80:
                continue
            L, M, S, lo95, hi95, ll = fit_lms_gpu(g)
            strata.append({"age_group": name, "sex": sxname, "n": int(len(g)),
                           "L": round(L, 3), "M": round(M, 2), "S": round(S, 4),
                           "lo": round(lo95, 2), "hi": round(hi95, 2)})
            print(f"{label:<6}{name+sxname:<9}{len(g):>6}{L:>7.3f}{M:>9.2f}{S:>7.3f}{lo95:>9.2f}{hi95:>9.2f}")
            cp.get_default_memory_pool().free_all_blocks()
    out["analytes"].append({"label": label, "ws": [ws_lo, ws_hi], "strata": strata})
json.dump(out, open(out_path("docs/lms_gpu.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("written docs/lms_gpu.json")
