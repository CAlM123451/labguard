#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""CPS 验证：用蒙特卡洛检验「k 次复查越线概率」公式是否成立。

模型（与 docs/CPS.md 一致）：每次测量 X_i = v·(1+N(0,CVi))·(1+N(0,CVa))，围绕当前值 v 独立波动；
问 k 次复查内「至少有一次越过阈值 T」的概率。

对比三种概率：
  (a) 我们的公式（反射原理）: 2·Φ̄(RD/√k)
  (b) 单次独立判定:           p = Φ̄(RD)；k 次独立至少一次 = 1-(1-p)^k
  (c) 模拟真值（1e7 次）
"""
import math
import sys
import numpy as np

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    sys.stderr.reconfigure(encoding="utf-8", errors="replace")

N = int(sys.argv[1]) if len(sys.argv) > 1 else 10_000_000
rng = np.random.default_rng(20261226)

CASES = [(5.5, 6.0, 4.8, 1.0), (5.9, 6.0, 4.8, 1.0), (3.2, 3.0, 4.8, 1.0), (4.0, 6.0, 4.8, 1.0)]


def Phi_bar(x):
    return 0.5 * math.erfc(x / math.sqrt(2))


def main():
    print(f"{'case':<22}{'k':>3}{'RD':>7}{'reflect 2Φ̄(RD/√k)':>20}{'indep 1-(1-p)^k':>18}{'sim':>10}")
    rows = []
    for v, t, cvi, cva in CASES:
        s = v * math.sqrt(cvi**2 + cva**2) / 100
        rd = abs(t - v) / s
        p = Phi_bar(rd)
        for k in (1, 2, 4, 10):
            # 每次复查独立围绕 v 波动
            xs = v + rng.normal(0, s, size=(k, N))
            if t > v:
                sim = float((np.max(xs, axis=0) > t).mean())
            else:
                sim = float((np.min(xs, axis=0) < t).mean())
            reflect = min(1.0, 2 * Phi_bar(rd / math.sqrt(k)))
            indep = 1 - (1 - p) ** k
            rows.append(dict(v=v, t=t, cvi=cvi, cva=cva, k=k, rd=round(rd, 4),
                             reflect=round(reflect, 5), indep=round(indep, 5), sim=round(sim, 5)))
            print(f"{v}->{t} CVi{cvi:<4} k={k:<2}{rd:>7.3f}{reflect:>20.4f}{indep:>18.4f}{sim:>10.4f}")
    # 判定：独立模型应吻合 sim（<0.01）；反射原理不吻合
    err_r = sum(abs(r["reflect"] - r["sim"]) for r in rows) / len(rows)
    err_i = sum(abs(r["indep"] - r["sim"]) for r in rows) / len(rows)
    print(f"\n平均 |误差|：独立模型 {err_i:.4f}   vs   反射原理 {err_r:.4f}")
    ok = err_i < 0.01 and err_i < err_r / 3
    print("结论：", "独立模型 P=1-(1-Φ̄(RD))^k 与模拟吻合 → CPS 公式正确" if ok else "独立模型不吻合 → 需检查")
    raise SystemExit(0 if ok else 1)


if __name__ == "__main__":
    main()
