#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""GPU 置换检验（permutation test）：NHANES 男女/组间的分布差异显著性。

问题：现在只有「描述统计」（均值/中位）——没有「这个差异显著吗」。
做法：对 17 个分析物，做「男 vs 女」两组的置换检验（Mann-Whitney 风格：均值差/中位差），
      在 4090 GPU 上 1e6 次置换 → p 值。
输出：docs/permutation_gpu.json
"""
import json
import os
import numpy as np
import pandas as pd
from _gpu_compat import cp, BACKEND, out_path
print("backend:", BACKEND)

CYCLES = {"2011": "G", "2013": "H", "2015": "I", "2017": "J"}
SPEC = [
    ("LBXSKSI", "血清钾", 1.0), ("LBXSNASI", "血清钠", 1.0), ("LBXSCLSI", "血清氯", 1.0),
    ("LBXSCR", "肌酐", 88.4), ("LBXSCA", "总钙", 0.2495), ("LBXSPH", "磷", 0.3229),
    ("LBXSCK", "肌酸激酶", 1.0), ("LBXSLDSI", "乳酸脱氢酶", 1.0), ("LBXSATSI", "ALT", 1.0),
    ("LBXSASSI", "AST", 1.0), ("LBXSAPSI", "ALP", 1.0), ("LBXSGTSI", "GGT", 1.0),
    ("LBXSTP", "总蛋白", 10.0), ("LBXSAL", "白蛋白", 10.0), ("LBXSTB", "总胆红素", 17.1),
    ("LBXSUA", "尿酸", 59.48), ("LBXSBU", "尿素", 1.0 / 2.8),
]
B = int(os.environ.get("LABGUARD_B", "1000000"))
frames = []
for y, s in CYCLES.items():
    b = pd.read_sas(f"data/BIOPRO_{s}.xpt")
    d = pd.read_sas(f"data/DEMO_{s}.xpt")[["SEQN", "RIAGENDR"]]
    frames.append(b.merge(d, on="SEQN"))
df = pd.concat(frames, ignore_index=True)
print("rows", len(df), "sex dist:", df["RIAGENDR"].value_counts().to_dict())

out = {"N_perm": B, "source": "NHANES 2011-2018", "test": "男 vs 女 均值差 置换检验", "analytes": []}
print(f"{'分析物':<10}{'n男':>7}{'n女':>7}{'Δ均值':>10}{'p值':>10}")
for col, label, fac in SPEC:
    if col not in df.columns:
        continue
    sub = df[[col, "RIAGENDR"]].dropna()
    v = (sub[col].values * fac).astype(np.float32)
    sex = sub["RIAGENDR"].values
    v1 = v[sex == 1]; v2 = v[sex == 2]
    if len(v1) < 30 or len(v2) < 30:
        continue
    obs = v1.mean() - v2.mean()
    n1 = len(v1)
    # GPU 置换：合并 → permute → 取前 n1 的均值差
    V = cp.asarray(np.concatenate([v1, v2])); n = len(V)
    diffs = []
    chunk = 5000
    for _ in range(B // chunk):
        idx = cp.random.randint(0, n, size=(chunk, n), dtype=cp.int32)
        s = V[idx]
        d = s[:, :n1].mean(axis=1) - s[:, n1:].mean(axis=1)
        diffs.append(d.get())
        cp.get_default_memory_pool().free_all_blocks()
    ds = np.concatenate(diffs)
    p = float((np.abs(ds) >= abs(obs)).mean())
    out["analytes"].append({"label": label, "n_male": int(n1), "n_female": int(len(v2)),
                            "diff_mean": round(float(obs), 3), "p_value": round(p, 5)})
    print(f"{label:<10}{n1:>7}{len(v2):>7}{obs:>10.2f}{p:>10.4f}")
json.dump(out, open(out_path("docs/permutation_gpu.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("written docs/permutation_gpu.json")
