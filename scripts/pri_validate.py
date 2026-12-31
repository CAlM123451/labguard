#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""PRI / TrendScore 的蒙特卡洛验证：
  1) PRI 覆盖性：个体化区间（均值 ± Z·√(CVi²+CVa²)·均值）应该「覆盖该个体 95% 的测量」；
     用模拟（个体稳态、每次测量 v·(1+N(0,CVi))·(1+N(0,CVa))）检验覆盖率是否 ≈95%。
  2) PRI vs 群体区间（WS/T 404 3.5-5.3）的敏感度：个体真实 set point=4.6 时，
     群体区间/个体化区间 谁更早发现「偏离」。
用法：python scripts/pri_validate.py [N]

输出：docs/pri_validate.json
"""
import json
import math
import sys
import numpy as np

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    sys.stderr.reconfigure(encoding="utf-8", errors="replace")

N = int(sys.argv[1]) if len(sys.argv) > 1 else 1_000_000
rng = np.random.default_rng(20261226)
Z = 1.96
CVa, CVi = 1.0, 4.8
GROUP = (3.5, 5.3)  # WS/T 404 血清钾


def main():
    out = {"N": N, "cva": CVa, "cvi": CVi, "group_interval": list(GROUP), "results": []}
    for sp in (4.0, 4.3, 4.6, 5.0):
        # 个体稳态：每次测量 = sp*(1+N(0,CVi))*(1+N(0,CVa))
        m = sp * (1 + rng.normal(0, CVi / 100, N)) * (1 + rng.normal(0, CVa / 100, N))
        # PRI：set point 用真值 sp（理想），半宽 = Z*sqrt(CVa²+CVi²)*sp/100
        hw = Z * math.sqrt(CVa**2 + CVi**2) / 100 * sp
        lo, hi = sp - hw, sp + hw
        cov_pri = float(((m >= lo) & (m <= hi)).mean()) * 100
        cov_grp = float(((m >= GROUP[0]) & (m <= GROUP[1])).mean()) * 100
        out["results"].append({
            "set_point": sp, "pri": [round(lo, 3), round(hi, 3)],
            "pri_coverage_pct": round(cov_pri, 2),
            "group_coverage_pct": round(cov_grp, 2),
        })
        print(f"sp={sp}  PRI=[{lo:.2f},{hi:.2f}]  PRI覆盖率={cov_pri:.2f}%  群体区间覆盖率={cov_grp:.2f}%")
    # 结论：PRI 覆盖率应 ≈95%
    ok = all(abs(r["pri_coverage_pct"] - 95.0) < 1.5 for r in out["results"])
    out["ok"] = ok
    print(f"\n结论：PRI 覆盖率 {'全部 ≈95% → 公式正确' if ok else '偏离 → 需检查'}")
    json.dump(out, open("docs/pri_validate.json", "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    raise SystemExit(0 if ok else 1)


if __name__ == "__main__":
    main()
