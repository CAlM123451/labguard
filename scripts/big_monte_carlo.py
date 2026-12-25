#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""1000 万次蒙特卡洛：验证 RCV 假阳性率 + 给出各项目/各 Z 的区间（numpy 向量化）。

输出：docs/big_mc_result.json（可复现；本地/服务器同一脚本）
运行：python scripts/big_monte_carlo.py [N]   # 默认 10_000_000
"""
import json
import sys
import numpy as np

N = int(sys.argv[1]) if len(sys.argv) > 1 else 10_000_000
SEED = 20261226
rng = np.random.default_rng(SEED)

# 项目 → (CVi%, CVa%)  与 delta.mbt 的 cvi_of 一致
ANALYTES = {
    "血钾": (4.8, 1.0),
    "肌酐": (5.9, 1.6),
    "血糖": (6.0, 2.0),
    "血红蛋白": (2.7, 1.0),
    "白细胞": (11.1, 2.0),
    "血钙": (2.3, 1.5),
    "血小板": (9.6, 2.0),
    "ALT": (15.3, 3.0),
}
Z_LIST = [1.65, 1.96, 2.58]


def trial(cvi, cva, z, n):
    # 两次独立抽样：value = (1+N(0,cvi))*(1+N(0,cva))
    prev = (1 + rng.normal(0, cvi / 100, n)) * (1 + rng.normal(0, cva / 100, n))
    cur = (1 + rng.normal(0, cvi / 100, n)) * (1 + rng.normal(0, cva / 100, n))
    ch = (cur - prev) / prev * 100.0
    rcv = np.sqrt(2) * z * np.sqrt((cva / 100) ** 2 + (cvi / 100) ** 2) * 100.0
    # ① 真值 μ 判据（严格理论形式）：|d| / 1 > rcv/100  → FP 应 ≈ 理论
    fp_mu = float((np.abs(cur - prev) > rcv / 100.0).mean())
    # ② 中点判据（delta_check 实现）：|d| / ((prev+cur)/2) > rcv/100
    ch_mid = (cur - prev) / ((prev + cur) / 2.0) * 100.0
    fp_mid = float((np.abs(ch_mid) > rcv).mean())
    fp = fp_mid
    se = (fp * (1 - fp) / n) ** 0.5
    lo, hi = max(0.0, fp - 1.96 * se), min(1.0, fp + 1.96 * se)
    return rcv, fp_mu, fp_mid, lo, hi


def main():
    out = {"seed": SEED, "N_per_trial": N, "rows": []}
    for name, (cvi, cva) in ANALYTES.items():
        for z in Z_LIST:
            rcv, fp_mu, fp_mid, lo, hi = trial(cvi, cva, z, N)
            # 理论双侧假阳性率 = 2*(1-Φ(z)) = erfc(z/√2)
            import math
            alpha = math.erfc(z / math.sqrt(2))
            out["rows"].append({
                "analyte": name, "cvi": cvi, "cva": cva, "z": z,
                "rcv_percent": round(rcv, 3),
                "fp_mu": round(fp_mu, 5), "fp_mid": round(fp_mid, 5),
                "fp_lo": round(lo, 5), "fp_hi": round(hi, 5),
                "theory": round(alpha, 5),
                "abs_diff_mu": round(abs(fp_mu - alpha), 5),
                "abs_diff_mid": round(abs(fp_mid - alpha), 5),
            })
            print(f"{name:<6} CVi={cvi:<5} CVa={cva:<4} Z={z:<4} RCV={rcv:6.2f}%  FP_mu={fp_mu*100:6.3f}%  FP_mid={fp_mid*100:6.3f}%  theory={alpha*100:5.2f}%")
    # 判定：真值 μ 判据应与理论一致（<0.1pp）；中点判据略高（分母是估计），允许 <1pp
    ok_mu = all(r["abs_diff_mu"] < 0.001 for r in out["rows"])
    ok_mid = all(r["abs_diff_mid"] < 0.01 for r in out["rows"])
    out["ok_mu"] = ok_mu
    out["ok_mid"] = ok_mid
    print(f"\nN={N} per trial；最大 |FP_mu-理论| = {max(r['abs_diff_mu'] for r in out['rows'])*100:.4f}pp；最大 |FP_mid-理论| = {max(r['abs_diff_mid'] for r in out['rows'])*100:.4f}pp")
    print("结论：", "真值 μ 判据 ≈ 理论（<0.1pp）；中点判据略高但 <1pp（分母是估计，可接受）" if ok_mu and ok_mid else "有偏差")
    with open("docs/big_mc_result.json", "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, indent=2)
    return 0 if (ok_mu and ok_mid) else 1


if __name__ == "__main__":
    sys.exit(main())
