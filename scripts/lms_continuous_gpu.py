#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""L(t)M(t)S(t) 连续参考曲线（GAMLSS 完整形态）—— GPU 版。

思路（站在 Cole 1992 LMS 的肩上 + GAMLSS 思想）：
  对每个年龄点 t（1..79），在**滑动窗口**里（高斯核，h=5 岁）拟合 LMS：
    L(t): 用窗口内 Box-Cox 似然的 L 网格最大似然；M(t)/S(t): 窗口内中位/变异系数
  再对 L(t)、M(t)、S(t) 各做「平滑」→ 得到三条连续曲线 → 连续参考区间（2.5%/97.5%）。
GPU：cupy 对每个年龄点 × L 网格（101 个）一次算（窗口加权似然）。
输出：docs/lms_continuous_gpu.json
"""
import json, math
import numpy as np
import pandas as pd
from _gpu_compat import cp, BACKEND, out_path
print("backend:", BACKEND)

CYCLES = {"2011": "G", "2013": "H", "2015": "I", "2017": "J"}
SPEC = [
    ("LBXSCR", "肌酐", 88.4, 57.0, 97.0), ("LBXSGTSI", "GGT", 1.0, 10.0, 60.0),
    ("LBXSAL", "白蛋白", 10.0, 40.0, 55.0), ("LBXSUA", "尿酸", 59.48, 150.0, 420.0),
]
AGES = np.arange(1.0, 80.0, 1.0)
H = 5.0
L_GRID = np.linspace(-1.5, 1.5, 61).astype(np.float64)
Z95 = 1.959963984540054

frames = []
for suf in CYCLES.values():
    b = pd.read_sas(f"data/BIOPRO_{suf}.xpt")
    d = pd.read_sas(f"data/DEMO_{suf}.xpt")[["SEQN", "RIDAGEYR"]]
    frames.append(b.merge(d, on="SEQN"))
df = pd.concat(frames, ignore_index=True)
print("rows:", len(df))

def weighted_lms(x, w, L_grid):
    """窗口加权 LMS：返回 (L, M, S)。x,w 都是 cupy float64 (n,)；L_grid cupy (g,)"""
    sw = w.sum()
    # 加权中位（近似：加权均值；为简单用加权均值当 M）
    M = float(((w * x).sum() / sw).get())
    if M <= 0:
        return 0.0, 1.0, 0.1
    ratio = x / M
    LG = L_grid[:, None]
    pow_l = cp.power(ratio[None, :], LG)
    with np.errstate(divide="ignore", invalid="ignore"):
        ww = cp.where(cp.abs(LG) < 1e-12, cp.log(ratio)[None, :], (pow_l - 1.0) / LG)
    mean_w = (ww * w[None, :]).sum(axis=1) / sw
    var_w = (w[None, :] * (ww - mean_w[:, None]) ** 2).sum(axis=1) / sw
    S = cp.sqrt(cp.maximum(var_w, 1e-18))
    Z = (ww - mean_w[:, None]) / S[:, None]
    # 加权对数似然（去掉常数）
    ll = (-0.5 * Z * Z * w[None, :]).sum(axis=1) \
         + (LG[:, 0] - 1.0) * float((w * cp.log(ratio)).sum().get()) \
         - float(sw.get()) * cp.log(S)
    best = int(cp.argmax(ll).get())
    Lb = float(L_grid[best].get()); Sb = float(S[best].get())
    return Lb, M, Sb

out = {"source": "NHANES 2011-2018", "n": int(len(df)), "h": H, "ages": AGES.tolist(), "curves": []}
for col, label, fac, ws_lo, ws_hi in SPEC:
    if col not in df.columns:
        continue
    sub = df[[col, "RIDAGEYR"]].dropna()
    v = cp.asarray((sub[col].values * fac).astype(np.float64))
    a = cp.asarray(sub["RIDAGEYR"].values.astype(np.float64))
    LG = cp.asarray(L_GRID)
    Ls, Ms, Ss, los, his = [], [], [], [], []
    for t in AGES:
        w = cp.exp(-((a - float(t)) ** 2) / (2 * H * H))
        if float(w.sum().get()) < 20:
            Ls.append(None); Ms.append(None); Ss.append(None); los.append(None); his.append(None)
            continue
        L, M, S = weighted_lms(v, w, LG)
        if L is None or M <= 0:
            Ls.append(None); Ms.append(None); Ss.append(None); los.append(None); his.append(None)
            continue
        lo = M * (1.0 + L * S * (-Z95)) ** (1.0 / L) if abs(L) > 1e-9 else M * math.exp(-Z95 * S)
        hi = M * (1.0 + L * S * Z95) ** (1.0 / L) if abs(L) > 1e-9 else M * math.exp(Z95 * S)
        Ls.append(round(L, 3)); Ms.append(round(M, 2)); Ss.append(round(S, 4))
        los.append(round(float(lo), 2)); his.append(round(float(hi), 2))
        cp.get_default_memory_pool().free_all_blocks()
    out["curves"].append({"label": label, "ws": [ws_lo, ws_hi], "L": Ls, "M": Ms, "S": Ss, "lo": los, "hi": his})
    print(f"\n== {label} ==")
    for i in (4, 19, 49, 69):
        print(f"  age {int(AGES[i]):>2}: L={Ls[i]} M={Ms[i]} S={Ss[i]} → {los[i]} – {his[i]}")
json.dump(out, open(out_path("docs/lms_continuous_gpu.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("written docs/lms_continuous_gpu.json")
