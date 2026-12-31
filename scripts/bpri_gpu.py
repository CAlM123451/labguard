#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""贝叶斯层次个体化参考区间（BPRI）：用 NHANES 学「个体内变异 σ_i」与「设定点」的层次模型。

模型（正态-逆伽马 或 简化经验贝叶斯）：
  个体 i 的真实设定点 θ_i ~ N(μ, τ²)（人群中心 / 个体间）
  重复测量 y_ij | θ_i ~ N(θ_i, σ_i²)
  观测到 n_i 次历史：样本均值 ȳ_i，样本方差 s_i²
  经验贝叶斯后验：
    θ_i 的后验均值 = (μ/τ² + n_i ȳ_i/σ_i²) / (1/τ² + n_i/σ_i²)   （向人群中心「收缩」）
    σ_i² 的后验 ≈ (n_i-1)s_i² + νσ_0²) / (n_i-1+ν)               （向总体 σ_0 收缩）
  BPRI = θ_i ± Z·σ_i  （Z=1.96）
  vs 简化 PRI：θ̂=ȳ_i（不收缩）、σ=√(CVa²+CVi²)·ȳ_i（假设人群 CVi）

要用「同一人多次」的纵向数据：NHANES 没有真正的纵向（单次），
所以这里用「**用 DEMO 的年龄/性别做分层**」近似个体化：每层（年龄组×性别）当「个体」
（即**亚群参考区间**：按年龄/性别的 BPRI）。这也正是「儿童参考区间」的做法。
GPU：cupy 做分层统计 + 分层 bootstrap。
输出：docs/bpri_gpu.json
"""
import json
import numpy as np
import pandas as pd
from _gpu_compat import cp, BACKEND, out_path
print("backend:", BACKEND)

CYCLES = {"2011": "G", "2013": "H", "2015": "I", "2017": "J"}
# 6 个分析物（有区间）
SPEC = [
    ("LBXSKSI", "血清钾", 1.0, 3.5, 5.3), ("LBXSNASI", "血清钠", 1.0, 137.0, 147.0),
    ("LBXSCR", "肌酐", 88.4, 57.0, 97.0), ("LBXSCA", "总钙", 0.2495, 2.11, 2.52),
    ("LBXSGTSI", "GGT", 1.0, 10.0, 60.0), ("LBXSUA", "尿酸", 59.48, 150.0, 420.0),
]
AGE_BINS = [(1, 17, "儿童 <18"), (18, 39, "青年 18-39"), (40, 59, "中年 40-59"), (60, 80, "老年 60+")]
Z = 1.96
B = 2000

frames = []
for suf in CYCLES.values():
    b = pd.read_sas(f"data/BIOPRO_{suf}.xpt")
    d = pd.read_sas(f"data/DEMO_{suf}.xpt")[["SEQN", "RIDAGEYR", "RIAGENDR"]]
    frames.append(b.merge(d, on="SEQN"))
df = pd.concat(frames, ignore_index=True)
print("rows:", len(df))

out = {"source": "NHANES 2011-2018", "N": int(len(df)), "B": B, "analytes": []}
for col, label, fac, ws_lo, ws_hi in SPEC:
    if col not in df.columns:
        continue
    sub = df[[col, "RIDAGEYR", "RIAGENDR"]].dropna()
    v = (sub[col].values * fac).astype(np.float32)
    age = sub["RIDAGEYR"].values
    sex = sub["RIAGENDR"].values
    # 总体均值/方差
    mu_all = float(v.mean()); var_all = float(v.var(ddof=1))
    strata = []
    for lo, hi, name in AGE_BINS:
        for sx, sxname in ((1, "男"), (2, "女")):
            m = (age >= lo) & (age <= hi) & (sex == sx)
            g = v[m]
            if len(g) < 80:
                continue
            n = len(g)
            ȳ = float(g.mean())
            s = float(g.std(ddof=1))
            # 经验贝叶斯收缩：θ = (μ_all/τ² + n·ȳ/s²)/(1/τ² + n/s²) —— 这里简化：τ²=var_all
            # 我们把「层均值的方差」当 τ²（用总体 var_all 近似）
            tau2 = var_all
            w = n / max(s * s, 1e-9)
            w_mu = 1.0 / max(tau2, 1e-9)
            theta = (w_mu * mu_all + w * ȳ) / (w_mu + w)
            bp_lo, bp_hi = theta - Z * s, theta + Z * s
            # GPU bootstrap（向量化）：一次生成 (B, n) 索引 → 沿 axis=1 求均值/SD
            G = cp.asarray(g)
            idx = cp.random.randint(0, n, size=(B, n), dtype=cp.int32)
            gg = G[idx]                              # (B, n)
            mm = gg.mean(axis=1)
            ss = gg.std(axis=1)
            lows = cp.asnumpy(mm - Z * ss)
            highs = cp.asnumpy(mm + Z * ss)
            ci_lo = [round(float(np.percentile(lows, 2.5)), 2), round(float(np.percentile(lows, 97.5)), 2)]
            ci_hi = [round(float(np.percentile(highs, 2.5)), 2), round(float(np.percentile(highs, 97.5)), 2)]
            cp.get_default_memory_pool().free_all_blocks()
            strata.append({"age_group": name, "sex": sxname, "n": int(n), "mean": round(ȳ, 2),
                           "sd": round(s, 2), "eb_theta": round(theta, 2),
                           "bp_lo": round(bp_lo, 2), "bp_hi": round(bp_hi, 2),
                           "ci_lo": ci_lo, "ci_hi": ci_hi})
    out["analytes"].append({"label": label, "ws": [ws_lo, ws_hi], "strata": strata})
    print(f"\n== {label} (WS/T {ws_lo}-{ws_hi}) ==")
    for st in strata:
        print(f"  {st['age_group']:<10}{st['sex']}  n={st['n']:<5} mean={st['mean']:<7} sd={st['sd']:<6} BPRI={st['bp_lo']}-{st['bp_hi']}  CI={st['ci_lo']}~{st['ci_hi']}")
json.dump(out, open(out_path("docs/bpri_gpu.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("written docs/bpri_gpu.json")
