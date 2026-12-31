#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""置换检验 p 值（GPU on 4090）：NHANES 男女两组的分析物分布差异有没有统计学显著性。

背景：库里已有「分布/区间/覆盖率」的描述统计，但没有**显著性检验**（评审容易问：男女差 0.1 算不算差？）。
做法：对每个分析物取「男 / 女」两组的均值差（Δ = mean(M) − mean(F)），
      把性别标签随机打乱 B 次（每次打乱后重算 Δ），
      → 双侧 p = (计数(|Δ_perm| ≥ |Δ_obs|) + 1) / (B + 1)。
      这是标准的两样本置换检验（不依赖正态假设）。

规模：B = 1,000,000 次置换 × 17 个分析物，4090 上约 1–2 分钟（cupy 向量化）。
没 GPU 也能跑：用 `_gpu_compat` 的 numpy 回退（慢，先用 LABGUARD_B=20000 验证）。

输出：docs/perm_pvalue.json
用法：
  python3 scripts/perm_pvalue_gpu.py                 # 默认 B=1,000,000
  LABGUARD_B=20000 LABGUARD_OUT=/tmp/p.json python3 scripts/perm_pvalue_gpu.py
"""
import json
import os
import sys
import time

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from _gpu_compat import cp, BACKEND, out_path  # noqa: E402

print("backend:", BACKEND)

B = int(os.environ.get("LABGUARD_B", "1000000"))
SEED = 20261231  # 固定种子 → 结果可复现
CHUNK = 5000  # 每次并行 5000 个置换（GPU 内存友好）

CYCLES = {"2011": "G", "2013": "H", "2015": "I", "2017": "J"}
# 与 nhanes_bootstrap17.py 同口径：列 → 显示名 → 换算系数（到标准单位）
ANALYTES = [
    ("LBXSKSI", "血清钾", 1.0),
    ("LBXSNASI", "血清钠", 1.0),
    ("LBXSCLSI", "血清氯", 1.0),
    ("LBXSCR", "肌酐", 88.4),
    ("LBXSCA", "总钙", 0.2495),
    ("LBXSPH", "无机磷", 0.3229),
    ("LBXSCK", "肌酸激酶", 1.0),
    ("LBXSLDSI", "乳酸脱氢酶", 1.0),
    ("LBXSATSI", "ALT", 1.0),
    ("LBXSASSI", "AST", 1.0),
    ("LBXSAPSI", "ALP", 1.0),
    ("LBXSGTSI", "GGT", 1.0),
    ("LBXSTP", "总蛋白", 10.0),
    ("LBXSAL", "白蛋白", 10.0),
    ("LBXSTB", "总胆红素", 17.1),
    ("LBXSUA", "尿酸", 59.48),
    ("LBXSBU", "尿素", 1.0 / 2.8),
]


def load():
    demo = pd.concat([pd.read_sas(f"data/DEMO_{s}.xpt") for s in CYCLES.values()],
                     ignore_index=True)
    bio = pd.concat([pd.read_sas(f"data/BIOPRO_{s}.xpt") for s in CYCLES.values()],
                    ignore_index=True)
    # RIAGENDR: 1=男, 2=女
    demo = demo[["SEQN", "RIAGENDR"]].dropna()
    df = bio.merge(demo, on="SEQN", how="inner")
    return df


def perm_test(v, is_male, seed):
    """两样本置换检验（双侧）：返回 (n_m, n_f, mean_m, mean_f, delta, p_value)。

    置换做法：对每个置换，随机选 n_m 个「男」下标（无放回）→ 重算均值差。
    GPU 上用「随机 key + 取前 n_m 小」实现无放回抽样（argsort/argpartition）。
    """
    v = np.asarray(v, dtype=np.float32)
    g = np.asarray(is_male, dtype=bool)
    n = len(v)
    n_m = int(g.sum())
    n_f = int(n - n_m)
    if n_m < 30 or n_f < 30:
        return None
    mean_m = float(v[g].mean())
    mean_f = float(v[~g].mean())
    delta = mean_m - mean_f

    V = cp.asarray(v)
    tot = float(V.sum().get())
    # 固定随机种子：cupy 与 numpy 回退都支持 cp.random.seed → 结果可复现
    cp.random.seed(seed)
    cnt = 0
    done = 0
    while done < B:
        b = min(CHUNK, B - done)
        # 每个置换：随机 key → argpartition 取最小的 n_m 个（精确无放回，恰好 n_m 个）
        keys = cp.random.random((b, n), dtype=cp.float32)
        sel = cp.argpartition(keys, n_m, axis=1)[:, :n_m]     # (b, n_m)
        s_m = V[sel].sum(axis=1)                              # (b,)
        delta_perm = s_m / n_m - (tot - s_m) / n_f
        cnt += int((cp.abs(delta_perm) >= abs(delta)).sum().get())
        done += b
        cp.get_default_memory_pool().free_all_blocks()
    p = (cnt + 1) / (B + 1)
    return dict(n_m=n_m, n_f=n_f, mean_m=round(mean_m, 4), mean_f=round(mean_f, 4),
                delta=round(delta, 4), p_value=p)


def main():
    df = load()
    out = {"B": B, "seed": SEED, "method": "two-sample permutation test (two-sided), 性别标签置换",
           "source": "NHANES 2011-2018 (DEMO + BIOPRO)", "n_rows": int(len(df)),
           "analytes": []}
    t0 = time.time()
    for idx, (col, label, fac) in enumerate(ANALYTES):
        if col not in df.columns:
            print(f"{label}: 无列 {col}，跳过")
            continue
        sub = df[[col, "RIAGENDR"]].dropna()
        if len(sub) < 200:
            print(f"{label}: n={len(sub)} 太少，跳过")
            continue
        v = sub[col].values * fac
        is_male = (sub["RIAGENDR"].values == 1)
        res = perm_test(v, is_male, SEED + idx)   # 每个分析物独立种子
        if res is None:
            print(f"{label}: 组内样本不足，跳过")
            continue
        res["label"] = label
        res["col"] = col
        res["seed"] = SEED + idx
        out["analytes"].append(res)
        print(f"{label:<8} n_m={res['n_m']:5d} n_f={res['n_f']:5d} "
              f"Δ={res['delta']:+9.3f} p={res['p_value']:.2e}")
    out["seconds"] = round(time.time() - t0, 1)
    dest = out_path("docs/perm_pvalue.json")
    json.dump(out, open(dest, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print(f"written {dest}  ({len(out['analytes'])} analytes, {out['seconds']}s)")


if __name__ == "__main__":
    main()
