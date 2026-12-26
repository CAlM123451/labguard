#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""临床决策阈值（CDL）vs 参考区间（RI）—— 用 NHANES 空腹血糖做对照。

文献：IFCC C-RIDL「Distinguishing reference intervals and clinical decision limits」
      Ozarda et al, Crit Rev Clin Lab Sci 2018, PMID 30047297。
问题：**「超出参考区间」≠「得病」** —— RI 描述「健康人群的 95% 分布」；
      CDL 是「与疾病/风险相关的诊断阈值」（如空腹血糖 ≥7.0 mmol/L = 糖尿病）。
做法：NHANES 空腹血糖（mmol/L）：
  - RI：WS/T 404 / 常用「3.9–6.1」（健康人群）
  - CDL：ADA「≥7.0」（糖尿病诊断）；「5.6–6.9」= 空腹血糖受损（IFG）
  统计：用 RI 判「异常」的比例 vs 用 CDL 判「糖尿病」的比例；**「用 RI 代替 CDL」的错分率**
  （FP：RI 异常但未达 CDL；FN：达 CDL 却 RI 正常）→ 量化「两种阈值不能互替」。
输出：docs/cdl_vs_ri.json
"""
import json
import numpy as np
import pandas as pd

CYCLES = {"2011": "G", "2013": "H", "2015": "I", "2017": "J"}
RI_LO, RI_HI = 3.9, 6.1      # 参考区间（健康人群，常用）
CDL_DM = 7.0                 # 糖尿病诊断阈值（ADA，空腹血糖）
CDL_IFG_LO = 5.6             # 空腹血糖受损（IFG）下限

frames = [pd.read_sas(f"data/BIOPRO_{s}.xpt") for s in CYCLES.values()]
df = pd.concat(frames, ignore_index=True)
v = (df["LBXSGL"].dropna().values * 0.05551)   # mg/dL → mmol/L
v = v[np.isfinite(v)]
n = len(v)

ri_abn = (v < RI_LO) | (v > RI_HI)       # 参考区间判「异常」
dm = v >= CDL_DM                          # 临床决策阈值判「糖尿病」
ifg = (v >= CDL_IFG_LO) & (v < CDL_DM)   # 空腹血糖受损

# 用 RI 代替 CDL 的错分
fp = int(((v > RI_HI) & (v < CDL_DM)).sum())     # RI 异常（高）但未达 DM
fn = 0                                            # 达 DM 必然 RI 异常（7.0>6.1）
tp = int((v >= CDL_DM).sum())
tn = int(((v >= RI_LO) & (v <= RI_HI) & (v < CDL_DM)).sum())

print(f"n={n}")
print(f"  参考区间异常率（<{RI_LO} 或 >{RI_HI}）: {ri_abn.mean()*100:.2f}%")
print(f"  糖尿病（CDL≥{CDL_DM}）: {dm.mean()*100:.2f}%")
print(f"  空腹血糖受损（IFG {CDL_IFG_LO}–{CDL_DM}）: {ifg.mean()*100:.2f}%")
print(f"  RI 异常但未达 DM（FP）: {fp} ({fp/n*100:.2f}%)")
print(f"  用 RI 判「需处理」= {ri_abn.mean()*100:.2f}%，用 CDL 判 = {dm.mean()*100:.2f}%")
print(f"  RI 判「异常」的人里，只有 {tp/max(int(ri_abn.sum()),1)*100:.1f}% 真的达到 CDL")

out = {"source": "NHANES 2011-2018", "n": int(n), "ri": [RI_LO, RI_HI], "cdl_dm": CDL_DM, "cdl_ifg_lo": CDL_IFG_LO,
       "ri_abnormal_pct": round(float(ri_abn.mean()*100), 2),
       "dm_pct": round(float(dm.mean()*100), 2),
       "ifg_pct": round(float(ifg.mean()*100), 2),
       "fp_ri_abn_not_dm": int(fp), "tp_dm": int(tp),
       "pct_ri_abn_that_is_dm": round(float(tp / max(int(ri_abn.sum()), 1) * 100), 1),
       "note": "RI=健康人群95%；CDL=疾病诊断阈值（ADA）。两者不能互替。"}
json.dump(out, open("docs/cdl_vs_ri.json", "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("written docs/cdl_vs_ri.json")
