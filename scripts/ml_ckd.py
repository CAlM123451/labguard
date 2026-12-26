#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""小而有意义的 ML：UCI CKD（400 例，ckd/notckd）→ 逻辑回归 + 特征重要性（5 折 CV）。

诚实定位：教学/方法示范（400 例、单中心、回顾性），**不是临床模型**。
输出：docs/ml_ckd.json
"""
import json
import warnings
import numpy as np
import pandas as pd
from sklearn.linear_model import LogisticRegression
from sklearn.model_selection import StratifiedKFold, cross_val_score
from sklearn.preprocessing import StandardScaler
from sklearn.metrics import roc_auc_score, confusion_matrix
from sklearn.impute import SimpleImputer

warnings.filterwarnings("ignore")
ATTRS = ["age", "bp", "sg", "al", "su", "rbc", "pc", "pcc", "ba", "bgr", "bu", "sc", "sod", "pot",
         "hemo", "pcv", "wbcc", "rbcc", "htn", "dm", "cad", "appet", "pe", "ane", "class"]
NUM = ["age", "bgr", "bu", "sc", "sod", "pot", "hemo", "pcv", "wbcc", "rbcc"]

rows = []
with open("docs/ckd_sample.arff", encoding="utf-8", errors="ignore") as f:
    in_data = False
    for line in f:
        line = line.strip()
        if line.lower().startswith("@data"):
            in_data = True
            continue
        if in_data and line and not line.startswith("%"):
            parts = [x.strip() for x in line.split(",")]
            if len(parts) < len(ATTRS):
                parts += [""] * (len(ATTRS) - len(parts))
            rows.append(dict(zip(ATTRS, parts[:len(ATTRS)])))
df = pd.DataFrame(rows)
print("rows:", len(df), "class:", df["class"].value_counts().to_dict())
X = df[NUM].replace("?", np.nan).apply(pd.to_numeric, errors="coerce").fillna(df[NUM].replace("?", np.nan).apply(pd.to_numeric, errors="coerce").median())
y = (df["class"].str.strip() == "ckd").astype(int).values
print("特征:", NUM, "正类(ckd):", int(y.sum()))

scaler = StandardScaler()
Xs = scaler.fit_transform(X.values)
cv = StratifiedKFold(5, shuffle=True, random_state=20261226)
clf = LogisticRegression(max_iter=5000)
aucs = cross_val_score(clf, Xs, y, cv=cv, scoring="roc_auc")
clf.fit(Xs, y)
coef = clf.coef_[0]
imp = {NUM[i]: round(float(coef[i]), 3) for i in np.argsort(-np.abs(coef))}
print(f"5 折 CV AUC = {aucs.mean():.3f} ± {aucs.std():.3f}")
print("特征重要性（标准化系数，按 |coef| 排序）:")
for k, v in imp.items():
    print(f"  {k:<6} {v:+.3f}")
# 阈值学习：用模型概率做决策 → 看不同阈值下的灵敏度/特异度
proba = clf.predict_proba(Xs)[:, 1]
for thr in (0.3, 0.5, 0.7):
    pred = (proba >= thr).astype(int)
    tn, fp, fn, tp = confusion_matrix(y, pred).ravel()
    sens = tp / (tp + fn) * 100
    spec = tn / (tn + fp) * 100
    print(f"  thr={thr}: 灵敏度={sens:.1f}% 特异度={spec:.1f}%")
out = {"source": "UCI CKD (id=336, 400 examples, CC BY 4.0)", "n": int(len(df)),
       "features": NUM, "cv_auc_mean": round(float(aucs.mean()), 3), "cv_auc_std": round(float(aucs.std()), 3),
       "coef": imp, "note": "逻辑回归 + 5 折 CV；教学示范，非临床模型（单中心 400 例回顾性）"}
json.dump(out, open("docs/ml_ckd.json", "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("written docs/ml_ckd.json")
