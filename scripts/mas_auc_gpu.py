#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""D. 多规则/多指标 AUC 对比：CKD 标签下，MAS vs 单指标 vs 逻辑回归 谁的判别力强？

用 UCI CKD（400 例，ckd/notckd）的标签 → 比较三种「评分」的 ROC AUC：
  1. MAS（labguard 的多指标联合异常评分）—— 需要「参考区间」→ 用 CKD 数据自己的范围？没有 → 改用「z 分数」
  2. 单指标（肌酐 sc）的 AUC
  3. 逻辑回归（10 特征）的 AUC —— 来自 ml_ckd.json（CV AUC 0.987）
做法：对 CKD 数据的 10 个数值特征，用「均值±2SD（本数据）」当参考区间近似 → 算 MAS → ROC AUC。
输出：docs/mas_auc_gpu.json
"""
import json
import warnings
import numpy as np
import pandas as pd
from _gpu_compat import out_path
from sklearn.metrics import roc_auc_score
from sklearn.linear_model import LogisticRegression
from sklearn.preprocessing import StandardScaler
from sklearn.model_selection import StratifiedKFold, cross_val_score

warnings.filterwarnings("ignore")
ATTRS = ["age", "bp", "sg", "al", "su", "rbc", "pc", "pcc", "ba", "bgr", "bu", "sc", "sod", "pot",
         "hemo", "pcv", "wbcc", "rbcc", "htn", "dm", "cad", "appet", "pe", "ane", "class"]
NUM = ["age", "bgr", "bu", "sc", "sod", "pot", "hemo", "pcv", "wbcc", "rbcc"]
rows = []
in_data = False
for line in open("docs/ckd_sample.arff", encoding="utf-8", errors="ignore"):
    line = line.strip()
    if line.lower().startswith("@data"):
        in_data = True; continue
    if in_data and line and not line.startswith("%"):
        p = [x.strip() for x in line.split(",")]
        if len(p) < len(ATTRS): p += [""] * (len(ATTRS) - len(p))
        rows.append(dict(zip(ATTRS, p[:len(ATTRS)])))
df = pd.DataFrame(rows)
# 只保留 class 是 ckd/notckd 的行
df = df[df["class"].isin(["ckd", "notckd"])].reset_index(drop=True)
X = df[NUM].replace("?", np.nan).apply(pd.to_numeric, errors="coerce")
X = X.fillna(X.median())
y = (df["class"] == "ckd").astype(int).values
print("n:", len(df), "ckd:", int(y.sum()))

# 1) 单指标 AUC（每个特征 vs label）
auc_single = {}
for c in NUM:
    auc_single[c] = round(float(roc_auc_score(y, X[c].values)), 3)
print("单指标 AUC:", auc_single)

# 2) MAS（用「本数据均值 ± 2SD」当参考区间近似 → 越界 z → w=min(z,1) → MAS）
mu = X.mean().values; sd = X.std().values
Z = np.abs(X.values - mu) / sd          # 简化「越界 z」
w = np.minimum(Z, 1.0)
mas = 100 * (1 - np.exp(-w.sum(axis=1)))
auc_mas = round(float(roc_auc_score(y, mas)), 3)
print("MAS AUC:", auc_mas)

# 3) 逻辑回归（10 特征）CV AUC
Xs = StandardScaler().fit_transform(X.values)
lr = LogisticRegression(max_iter=5000)
cv = StratifiedKFold(5, shuffle=True, random_state=20261226)
auc_lr = cross_val_score(lr, Xs, y, cv=cv, scoring="roc_auc")
print(f"逻辑回归 5 折 CV AUC: {auc_lr.mean():.3f} ± {auc_lr.std():.3f}")
out = {"source": "UCI CKD (400)", "n": int(len(df)),
       "auc_single": auc_single, "auc_mas": auc_mas,
       "auc_logreg_cv_mean": round(float(auc_lr.mean()), 3),
       "auc_logreg_cv_std": round(float(auc_lr.std()), 3),
       "note": "MAS 用本数据均值±2SD 近似参考区间（非 labguard 的 WS/T 区间）；仅比较判别力"}
json.dump(out, open(out_path("docs/mas_auc_gpu.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("written docs/mas_auc_gpu.json")
