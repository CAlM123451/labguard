#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""规则阈值网格（全量版）：把 42 条危急值规则里「NHANES 有公开列」的都算一遍。

与 threshold_grid_gpu.py（14 条）的区别：
  - 覆盖 BIOPRO（生化）+ CBC（血常规）两个文件 → 22 条规则有真实人群数据；
  - 判定符号严格照 `labguard/critical.mbt` 的 `check` 写（`<`/`>` 还是 `<=`/`>=`）；
  - 含随机数？不含 —— 纯计数，cupy 与 numpy 结果逐位相同。

用法：
  python3 scripts/threshold_grid_full.py                  # 写 docs/threshold_grid_full.json
  LABGUARD_OUT=/tmp/x.json python3 scripts/threshold_grid_full.py   # 写到临时文件（别覆盖证据）
"""
import json
import os
import sys

import numpy as np
import pandas as pd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from _gpu_compat import cp, BACKEND, out_path  # noqa: E402

print("backend:", BACKEND)
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))


def _load():
    bio = [pd.read_sas(f"data/BIOPRO_{s}.xpt") for s in ("G", "H", "I", "J")]
    cbc = [pd.read_sas(f"data/CBC_{s}.xpt") for s in ("G", "H", "I", "J")]
    bio = pd.concat(bio, ignore_index=True)
    cbc = pd.concat(cbc, ignore_index=True)
    # 以 SEQN 对齐（两个文件都有 SEQN）
    return bio.merge(cbc, on="SEQN", how="left")


# 规则表：(id, 显示名, 取值函数(df) -> np.float32 数组, 当前低阈, 当前高阈, 低网格, 高网格, 低比较符, 高比较符)
# 比较符照 labguard/critical.mbt 的 check 写：'<' / '>' / '<=' / '>='。
# 阈值单位 = 标准单位（mmol/L、g/L、U/L、μmol/L、×10⁹/L、×10¹²/L、%、g/L…）。
RULES = [
    # ---------- BIOPRO（生化）----------
    ("potassium", "血清钾", lambda d: d["LBXSKSI"].values * 1.0,
     3.0, 6.0, [2.5, 2.8, 3.0, 3.5], [5.5, 6.0, 6.5], "<", ">"),
    ("sodium", "血清钠", lambda d: d["LBXSNASI"].values * 1.0,
     120.0, 160.0, [115, 120, 125, 130], [150, 155, 160, 165], "<", ">"),
    ("chloride", "血清氯", lambda d: d["LBXSCLSI"].values * 1.0,
     80.0, 120.0, [75, 80, 85, 90], [110, 115, 120, 125], "<=", ">="),
    ("creatinine", "肌酐", lambda d: d["LBXSCR"].values * 88.4,
     None, 707.0, [], [450, 530, 650, 707, 900], "<=", ">"),
    ("calcium", "总钙", lambda d: d["LBXSCA"].values * 0.2495,
     1.5, 3.5, [1.5, 1.75, 2.0], [2.75, 3.0, 3.5], "<", ">"),
    ("phosphorus", "无机磷", lambda d: d["LBXSPH"].values * 0.3229,
     0.3, 2.58, [0.2, 0.3, 0.4], [2.0, 2.58, 3.0], "<=", ">="),
    ("glucose", "血糖", lambda d: d["LBXSGL"].values * 0.0555,
     2.8, 22.2, [1.1, 1.7, 2.2, 2.8, 3.0], [16.7, 22.2, 27.8, 33.3], "<", ">"),
    ("ck", "肌酸激酶", lambda d: d["LBXSCK"].values * 1.0,
     None, 1000.0, [], [500, 1000, 2000], "<", ">"),
    ("alt", "谷丙转氨酶", lambda d: d["LBXSATSI"].values * 1.0,
     None, 1000.0, [], [100, 200, 500, 1000, 2000], "<=", ">="),
    ("ast", "谷草转氨酶", lambda d: d["LBXSASSI"].values * 1.0,
     None, 1000.0, [], [100, 200, 500, 1000, 2000], "<=", ">="),
    ("total_protein", "总蛋白", lambda d: d["LBXSTP"].values * 10.0,
     30.0, 100.0, [25, 30, 40], [90, 100, 110], "<=", ">="),
    ("albumin", "白蛋白", lambda d: d["LBXSAL"].values * 10.0,
     20.0, 80.0, [15, 20, 25], [70, 80, 90], "<=", ">="),
    ("bilirubin", "总胆红素", lambda d: d["LBXSTB"].values * 17.1,
     None, 342.0, [], [171, 256, 342, 513], "<=", ">"),
    ("uric_acid", "尿酸", lambda d: d["LBXSUA"].values * 59.48,
     None, 900.0, [], [600, 750, 900, 1000], "<=", ">="),
    ("urea", "尿素", lambda d: d["LBXSBU"].values * (1.0 / 2.8),
     1.1, 28.6, [0.8, 1.1, 1.5], [20, 28.6, 35], "<=", ">="),
    ("triglyceride", "甘油三酯", lambda d: d["LBXSTR"].values * 0.0113,
     None, 11.3, [], [5.6, 11.3, 22.6], "<=", ">="),
    # ---------- CBC（血常规）----------
    ("wbc", "白细胞", lambda d: d["LBXWBCSI"].values * 1.0,
     2.0, 30.0, [1.5, 2.0, 3.0], [20, 30, 50], "<", ">"),
    ("hemoglobin", "血红蛋白", lambda d: d["LBXHGB"].values * 10.0,
     60.0, None, [45, 50, 60, 70, 80], [], "<", ">"),
    ("platelet", "血小板", lambda d: d["LBXPLTSI"].values * 1.0,
     30.0, None, [10, 20, 30, 50], [], "<", ">"),
    ("rbc", "红细胞", lambda d: d["LBXRBCSI"].values * 1.0,
     2.0, 6.6, [1.5, 2.0, 2.5], [6.0, 6.6, 7.0], "<=", ">="),
    ("hematocrit", "红细胞压积", lambda d: d["LBXHCT"].values * 1.0,
     20.0, 60.0, [15, 20, 25], [55, 60], "<=", ">="),
    ("anc", "中性粒细胞绝对值",
     lambda d: d["LBXWBCSI"].values * d["LBXNEPCT"].values / 100.0,
     0.5, None, [0.2, 0.5, 1.0, 1.5], [], "<", ">"),
]

# 没有 NHANES 公开列的规则（如实跳过，不硬凑）
NO_DATA = [
    "troponin", "inr", "ph", "paco2", "pao2", "lactate", "ammonia", "amylase",
    "d_dimer", "fibrinogen", "aptt", "ionized_calcium", "bicarbonate", "magnesium",
    "procalcitonin", "nt_probnp", "cholinesterase", "myoglobin", "ckmb", "pt",
]


def hit_rate(V, t, op, n):
    if op == "<":
        c = (V < t).sum()
    elif op == ">":
        c = (V > t).sum()
    elif op == "<=":
        c = (V <= t).sum()
    else:  # ">="
        c = (V >= t).sum()
    return round(float(c.get()) / n * 100, 4)


def main():
    df = _load()
    out = {
        "source": "NHANES 2011-2018 (BIOPRO + CBC)",
        "n_rows": int(len(df)),
        "rules": [],
        "no_data": NO_DATA,
        "note": "命中率 = 该规则阈值在 NHANES 人群中的比例；比较符照 labguard/critical.mbt 的 check 写。"
                "anc 由 LBXWBCSI × LBXNEPCT / 100 推算（NHANES 无 ANC 直接测量）。"
                "NHANES 是美国人群、与中国 WS/T 404 参考人群不同（方法/人群不同，并不直接矛盾），读数仅作「阈值一档之差会差多少倍」的敏感性参考。",
    }
    print(f"{'规则':<14}{'n':>7}{'当前低/高':>16}{'当前命中':>10}{'低候选(命中率)':>44}{'高候选(命中率)':>44}")
    for rid, label, getter, lo, hi, lo_grid, hi_grid, lo_op, hi_op in RULES:
        raw = getter(df)
        v = raw[np.isfinite(raw)]
        n = len(v)
        if n == 0:
            print(f"{rid:<14} (无有效值，跳过)")
            continue
        V = cp.asarray(v.astype(np.float32))
        cur = 0.0
        if lo is not None:
            cur += hit_rate(V, lo, lo_op, n)
        if hi is not None:
            cur += hit_rate(V, hi, hi_op, n)
        lo_res = [{"t": t, "rate_pct": hit_rate(V, t, lo_op, n)} for t in lo_grid]
        hi_res = [{"t": t, "rate_pct": hit_rate(V, t, hi_op, n)} for t in hi_grid]
        out["rules"].append({
            "id": rid, "label": label, "n": int(n), "lo": lo, "hi": hi,
            "lo_op": lo_op, "hi_op": hi_op,
            "current_hit_pct": round(cur, 4),
            "lo_grid": lo_res, "hi_grid": hi_res,
        })
        ls = " ".join(f"{x['t']}:{x['rate_pct']}%" for x in lo_res) or "-"
        hs = " ".join(f"{x['t']}:{x['rate_pct']}%" for x in hi_res) or "-"
        print(f"{label:<14}{n:>7}{str(lo)+'/'+str(hi):>16}{cur:>9.2f}%{ls:>44}{hs:>44}")
        cp.get_default_memory_pool().free_all_blocks()

    dest = out_path("docs/threshold_grid_full.json")
    json.dump(out, open(dest, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print(f"written {dest}  ({len(out['rules'])} rules, no-data {len(NO_DATA)})")


if __name__ == "__main__":
    main()
