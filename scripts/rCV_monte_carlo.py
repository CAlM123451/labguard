#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""RCV 公式的蒙特卡洛验证（numpy，纯合成数据）。

验证什么：
  RCV = √2·Z·√(CVa²+CVi²) 在「无真实变化（稳态）」下的假阳性率是否 ≈ α。
  理论上 Z=1.96 → 双侧 95% → 假阳性率 ≈ 5%；
  Z=1.65（单侧）→ ≈ 10% 单侧。

做法（关键）：上一次、本次各自是「同一个个体」的独立抽样：
  value = 均值 × (1 + N(0,CVi)) × (1 + N(0,CVa))
  两次独立抽样 → 差的方差 = 2×(CVi²+CVa²) → 与 RCV 的 √2 一致。
  （若把 CVa 当「两次都加同一个偏差」就错了——见 docs/MONTE_CARLO.md 的「踩坑」）

用法：python scripts/rCV_monte_carlo.py
"""
import numpy as np

rng = np.random.default_rng(20261225)
N = 200_000
analytes = {
    "血钾": (4.8, 1.0),
    "肌酐": (5.9, 1.6),
    "血糖": (6.0, 2.0),
    "血红蛋白": (2.7, 1.0),
}


def trial(cvi, cva, z, n=N):
    prev = 1.0 * (1 + rng.normal(0, cvi / 100, n)) * (1 + rng.normal(0, cva / 100, n))
    cur = 1.0 * (1 + rng.normal(0, cvi / 100, n)) * (1 + rng.normal(0, cva / 100, n))
    ch = (cur - prev) / prev * 100
    rcv = np.sqrt(2) * z * np.sqrt((cva / 100) ** 2 + (cvi / 100) ** 2) * 100
    fp = float((np.abs(ch) > rcv).mean())
    return rcv, fp


print(f"{'项目':<8}{'CVi%':>6}{'CVa%':>6}{'Z':>6}{'RCV%':>10}{'假阳性率':>12}{'理论≈':>8}")
rows = []
for name, (cvi, cva) in analytes.items():
    for z, alpha in ((1.96, 5.0), (1.65, 10.0)):
        rcv, fp = trial(cvi, cva, z)
        rows.append((name, cvi, cva, z, rcv, fp, alpha))
        print(f"{name:<8}{cvi:>6.1f}{cva:>6.1f}{z:>6.2f}{rcv:>10.2f}{fp*100:>11.2f}%{alpha:>7.1f}%")

# 判据：假阳性率与理论值的偏差 < 1 个百分点
ok = all(abs(fp * 100 - alpha) < 1.0 for (_, _, _, _, _, fp, alpha) in rows)
print("\n结论：", "全部在理论值 ±1 个百分点内 → RCV 公式与实现一致" if ok else "有偏差 → 需检查")
raise SystemExit(0 if ok else 1)
