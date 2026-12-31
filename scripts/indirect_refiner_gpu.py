#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""间接法参考区间（refineR 思想）——「用常规数据估计参考区间」，不需要「健康人」。

文献：Ammer et al (2021) Sci Rep, PMID 34362961（refineR）；Ammer 2023 J Appl Lab Med（实用指南）。
思路：真实世界数据 = 「非病理性（健康）分布」 + 「病理性分布」的混合。
  1. 去掉离群（±4 SD 或 IQR）；
  2. 拟合「偏态正态（Box-Cox）主峰」（对应非病理性）；
  3. 把主峰之外的部分当「病理」→ 迭代：用主峰（正态/Box-Cox）反卷积出「非病理的 2.5%/97.5%」。
数据：NHANES 26,673 人（横断面，正常人群为主）→ 人为「混入病理性」：把 30% 的人的值乘 1.8 模拟「病人」。
输出：docs/indirect_refiner_gpu.json
"""
import json, math
import numpy as np
import pandas as pd
from _gpu_compat import out_path

CYCLES = {"2011": "G", "2013": "H", "2015": "I", "2017": "J"}
SPEC = [
    ("LBXSCR", "肌酐", 88.4, 57.0, 97.0), ("LBXSGTSI", "GGT", 1.0, 10.0, 60.0),
    ("LBXSAL", "白蛋白", 10.0, 40.0, 55.0), ("LBXSUA", "尿酸", 59.48, 150.0, 420.0),
]
Z95 = 1.959963984540054
rng = np.random.default_rng(20261226)

frames = []
for suf in CYCLES.values():
    b = pd.read_sas(f"data/BIOPRO_{suf}.xpt")
    frames.append(b)
df = pd.concat(frames, ignore_index=True)

def lms_fit_np(x):
    """返回 (L, M, S, lo, hi) —— 用 L 网格 61 个最大似然（同 LMS）。"""
    x = np.sort(x.astype(np.float64))
    n = len(x); m = x[n // 2]
    lg = np.linspace(-2.5, 2.5, 101)
    if m <= 0:
        return None
    ratio = x / m
    LL = []
    for l in lg:
        if abs(l) < 1e-12:
            w = np.log(ratio)
        else:
            w = (ratio ** l - 1.0) / l
        w = w - w.mean()
        sd = w.std()
        if sd <= 1e-15:
            LL.append(-1e300); continue
        ll = -0.5 * n * (np.log(2 * math.pi) + 1.0) - n * math.log(sd + 1e-300) + (l - 1) * np.log(ratio).sum() - n * math.log(m)
        LL.append(ll)
    best = int(np.argmax(LL)); l = float(lg[best])
    w = np.log(ratio) if abs(l) < 1e-12 else (ratio ** l - 1.0) / l
    w = w - w.mean(); sd = w.std()
    lo = m * (np.exp(-Z95 * sd) if abs(l) < 1e-12 else (1 + l * sd * -Z95) ** (1 / l))
    hi = m * (np.exp(Z95 * sd) if abs(l) < 1e-12 else (1 + l * sd * Z95) ** (1 / l))
    return l, m, sd, float(lo), float(hi)

def refiner_indirect(x, iters=3):
    """简化 refineR：反复拟合「主体（非病理）的 Box-Cox 正态」→ 去掉主峰外的尾巴 → 收敛。"""
    cur = np.sort(x.astype(np.float64))
    for _ in range(iters):
        r = lms_fit_np(cur)
        if r is None:
            return None
        l, m, s, lo, hi = r
        # 主体判据（更严格）：Box-Cox 变换后 z ∈ [-2.5, 2.5] 的点保留（refineR 思路：
        # 病理分布在主峰外 → 用更窄的 z 区间把「主峰」留下，反复收敛）
        r_ = cur / m
        z = (np.log(r_) if abs(l) < 1e-12 else (r_ ** l - 1.0) / l) / max(s, 1e-12)
        keep = cur[np.abs(z) <= 2.5]
        if len(keep) < 50 or len(keep) == len(cur):
            break
        cur = keep
    return lms_fit_np(cur)

out = {"source": "NHANES 2011-2018", "method": "refineR-style indirect (Ammer 2021, PMID 34362961)", "analytes": []}
print(f"{'分析物':<6}{'直接(健康)':>24}{'间接(混合,10%病人)':>26}{'直接(混合)':>22}")
for col, label, fac, ws_lo, ws_hi in SPEC:
    if col not in df.columns:
        continue
    v0 = df[col].dropna().values * fac
    v0 = v0[v0 > 0]
    # 直接法（全人群 = 健康为主）→ LMS
    direct = lms_fit_np(v0)
    # 混合：30% 的病人乘 1.8（模拟病理升高）
    mask = rng.random(len(v0)) < 0.10
    vm = v0.copy(); vm[mask] *= 1.8
    # 直接法（混合）：直接对混合拟合 LMS（会被病理拉偏）
    direct_mix = lms_fit_np(vm)
    # 间接法：refineR-style
    ind = refiner_indirect(vm)
    out["analytes"].append({"label": label,
        "direct_healthy": [round(direct[3], 2), round(direct[4], 2)] if direct else None,
        "direct_mixed": [round(direct_mix[3], 2), round(direct_mix[4], 2)] if direct_mix else None,
        "indirect_mixed": [round(ind[3], 2), round(ind[4], 2)] if ind else None,
        "L_indirect": round(ind[0], 3) if ind else None})
    print(f"{label:<6}{str(out['analytes'][-1]['direct_healthy']):>24}{str(out['analytes'][-1]['indirect_mixed']):>26}{str(out['analytes'][-1]['direct_mixed']):>22}")
json.dump(out, open(out_path("docs/indirect_refiner_gpu.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("written docs/indirect_refiner_gpu.json")
