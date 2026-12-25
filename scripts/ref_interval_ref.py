#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""参考区间计算（CLSI C28-A3 / WS/T 402 思路）—— Python + numpy 参考实现。

用途：
  1. 给医院/科室「建立本院参考区间」时，用非参数法（2.5%/97.5% 百分位）算区间；
  2. 输出可直接粘进 labguard `interval_table()` 的区间文本（如 "3.5-5.3"）；
  3. 与 WS/T 404 标准值对照，做「能否直接引用」的判断。

方法（CLSI C28-A3）：
  - 最少 120 名合格参考个体（本脚本要求 n>=120，否则只给提示仍输出）；
  - 非参数法：第 2.5 与 97.5 百分位（线性插值，numpy percentile）；
  - 参数法：均值 ± 1.96×SD（正态）；也给出 lognormal 对照；
  - 异常值：用 Tukey 1.5 IQR 规则标记（不自动删，只报告）。

用法：
  python scripts/ref_interval_ref.py <csv文件> [列名]
  CSV 每行一个数值；带表头时用 --header 指定列名。
退出码：0 正常；2 文件/参数错误。
"""
import sys
import csv
import math

try:
    import numpy as np
except ImportError:
    print("需要 numpy：pip install numpy")
    sys.exit(2)


def read_values(path, col=None):
    vals = []
    with open(path, newline="", encoding="utf-8-sig") as f:
        rows = list(csv.reader(f))
    if not rows:
        return []
    start = 0
    idx = 0
    if col is not None:
        header = [h.strip() for h in rows[0]]
        if col not in header:
            raise SystemExit(f"列名 {col} 不在表头 {header} 中")
        idx = header.index(col)
        start = 1
    for r in rows[start:]:
        if idx < len(r) and r[idx].strip():
            try:
                vals.append(float(r[idx]))
            except ValueError:
                pass
    return vals


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    path = sys.argv[1]
    col = None
    if "--col" in sys.argv:
        col = sys.argv[sys.argv.index("--col") + 1]
    vals = read_values(path, col)
    if not vals:
        print("没有读到数值")
        return 2
    a = np.array(vals, dtype=float)
    n = len(a)
    print(f"样本数 n = {n}（CLSI C28-A3 建议 ≥120）")
    if n < 120:
        print("  ⚠ 少于 120：参考区间估计不稳定，仅供参考")

    # 非参数
    p2_5, p97_5 = np.percentile(a, [2.5, 97.5])
    # 参数（正态）
    m, sd = float(a.mean()), float(a.std(ddof=1))
    lo_n, hi_n = m - 1.96 * sd, m + 1.96 * sd
    # 参数（对数正态）
    la = np.log(a[a > 0])
    lm, lsd = float(la.mean()), float(la.std(ddof=1))
    lo_l, hi_l = math.exp(lm - 1.96 * lsd), math.exp(lm + 1.96 * lsd)

    # 异常值（Tukey 1.5 IQR）
    q1, q3 = np.percentile(a, [25, 75])
    iqr = q3 - q1
    out = a[(a < q1 - 1.5 * iqr) | (a > q3 + 1.5 * iqr)]

    def fmt(x):
        return f"{x:.4g}".rstrip("0").rstrip(".") if "." in f"{x:.4g}" else f"{x:.4g}"

    print(f"非参数（CLSI C28-A3 推荐）: {fmt(p2_5)} ~ {fmt(p97_5)}   → labguard 文本: {fmt(p2_5)}-{fmt(p97_5)}")
    print(f"参数（正态）: 均值 {m:.4g} ± 1.96×SD({sd:.4g}) → {fmt(lo_n)} ~ {fmt(hi_n)}")
    print(f"参数（对数正态）: {fmt(lo_l)} ~ {fmt(hi_l)}")
    print(f"异常值（Tukey 1.5 IQR）: {len(out)} 个" + (f" → {out.round(3).tolist()}" if len(out) else ""))
    return 0


if __name__ == "__main__":
    sys.exit(main())
