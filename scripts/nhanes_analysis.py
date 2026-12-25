#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""用 NHANES 公开数据（CDC/NCHS，公共领域）核验 WS/T 404 参考区间的适用性。

数据：NHANES 2017-2018 生化常规（BIOPRO_J）—— 血清钾、钠、肌酐、血糖、总钙、总胆红素。
      n≈5900 名美国人群（经过抽样设计，非中国人群）。
目的：
  - 看「中国标准 WS/T 404 的区间」在另一人群里覆盖了多少（期望 ~95%）；
  - 用 CLSI C28-A3 的非参数法算美国人群区间，并与 WS/T 404 对比；
  - 这只是「方法演示/对照」，不是「推翻 WS/T 404」——人群不同，参考区间本就应本地化
    （WS/T 402 / CLSI C28-A3 都这么说）。

用法：python scripts/nhanes_analysis.py
"""
import numpy as np
import pandas as pd

CSV = "examples/nhanes_2017_2018_lab.csv"

# WS/T 404 中国成人区间（与 date source 一致）
WST = {
    "potassium": (3.5, 5.3, "WS/T 404.3-2012"),
    "sodium": (137.0, 147.0, "WS/T 404.3-2012"),
    "creatinine": (57.0, 97.0, "WS/T 404.5-2015 男 20-59（此处不分性别，仅演示）"),
    "glucose": (3.9, 6.1, "中国糖尿病指南空腹 3.9-6.1（非 WS/T 404）"),
    "calcium": (2.11, 2.52, "WS/T 404.6-2015"),
    "total_bilirubin": (0.0, 21.0, "WS/T 404.4-2018 女 ≤21（此处取保守 21，仅演示）"),
}


def strata(df, age_lo, age_hi, sex):
    """按年龄/性别筛（sex: 1=男 2=女）"""
    if "age" not in df.columns:
        return df
    d = df
    if age_lo is not None:
        d = d[(d["age"] >= age_lo) & (d["age"] < age_hi)]
    if sex is not None:
        d = d[d["sex"] == sex]
    return d


def main():
    df = pd.read_csv(CSV)
    n = len(df)
    print(f"NHANES 2017-2018 生化数据：{n} 行（公开数据，CDC/NCHS，公共领域）\n")
    print(f"{'项目':<16}{'n':>6}{'WS/T 404':>16}{'NHANES 2.5%':>13}{'NHANES 97.5%':>14}{'落在区间内':>12}")
    for col, (lo, hi, src) in WST.items():
        v = df[col].dropna().values
        p2_5, p97_5 = np.percentile(v, [2.5, 97.5])
        inside = ((v >= lo) & (v <= hi)).mean() * 100
        print(f"{col:<16}{len(v):>6}{f'{lo}-{hi}':>16}{p2_5:>13.2f}{p97_5:>14.2f}{inside:>11.1f}%")
    # 分层：20~59 岁男性（WS/T 404.5 男性肌酐区间对应人群）
    sub = strata(df, 20, 60, 1)
    if len(sub) > 0 and "age" in df.columns:
        print(f"\n--- 20~59 岁男性（n={len(sub)}）---")
        print(f"{'项目':<16}{'WS/T 404':>16}{'2.5%':>10}{'97.5%':>10}{'落在区间内':>12}")
        wst_m = {
            "potassium": (3.5, 5.3),
            "sodium": (137.0, 147.0),
            "creatinine": (57.0, 97.0),
            "calcium": (2.11, 2.52),
            "total_bilirubin": (0.0, 21.0),
        }
        for col, (lo, hi) in wst_m.items():
            v = sub[col].dropna().values
            p2_5, p97_5 = np.percentile(v, [2.5, 97.5])
            inside = ((v >= lo) & (v <= hi)).mean() * 100
            print(f"{col:<16}{f'{lo}-{hi}':>16}{p2_5:>10.2f}{p97_5:>10.2f}{inside:>11.1f}%")

    print("\n说明：")
    print("- 「落在区间内」= 美国人群数据里，有多少比例落在 WS/T 404 的中国区间内（理论约 95%）；")
    print("- 若偏离 95% 较多 → 说明参考区间**必须本地化**（WS/T 402 / CLSI C28-A3 的核心立场），")
    print("  这正是 labguard 把「参考区间表 + validate_interval(WS/T 402)」做成可配置/可验证的原因；")
    print("- 本脚本只做方法演示，不构成对 WS/T 404 的否定，也不用于临床决策。")


if __name__ == "__main__":
    main()
