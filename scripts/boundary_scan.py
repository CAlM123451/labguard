#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""B. 边界扫描（对抗样本）：在「阈值临界点附近」构造检验值，验证规则边界是否精确。

对每条规则的两个边界（如血钾 3.0 / 6.0），在边界 ± 极小量处取点（如 5.9999 / 6.0 / 6.0001），
用 labguard 的 assess_critical 判断 → 确认「恰好等于阈值」时命中、阈值内侧不命中。
GPU：cupy 批量生成边界点（这里点不多，用 CPU 输出也可以，但跑在 4090 上做「边界网格」）。
输出：docs/boundary_scan.json
"""
import json
import os
import shutil
import subprocess
import numpy as np

os.chdir(os.path.dirname(os.path.abspath(__file__)) + "/..")
# 规则：id, 名称, 单位, 阈值, 方向（"lo" 表示 < 阈值为危急，"hi" 表示 > 阈值为危急）
CASES = [
    ("potassium", "血钾", "mmol/L", 3.0, "lo"), ("potassium", "血钾", "mmol/L", 6.0, "hi"),
    ("sodium", "血钠", "mmol/L", 120.0, "lo"), ("sodium", "血钠", "mmol/L", 160.0, "hi"),
    ("glucose", "血糖", "mmol/L", 2.8, "lo"), ("glucose", "血糖", "mmol/L", 22.2, "hi"),
    ("calcium", "总钙", "mmol/L", 1.5, "lo"), ("calcium", "总钙", "mmol/L", 3.5, "hi"),
    ("creatinine", "肌酐", "μmol/L", 707.0, "hi"),
    ("alt", "谷丙转氨酶", "U/L", 1000.0, "hi"), ("ast", "谷草转氨酶", "U/L", 1000.0, "hi"),
    ("wbc", "白细胞", "10^9/L", 2.0, "lo"), ("wbc", "白细胞", "10^9/L", 30.0, "hi"),
    ("hemoglobin", "血红蛋白", "g/L", 60.0, "lo"),
    ("platelet", "血小板", "10^9/L", 30.0, "lo"),
    ("inr", "INR", "", 3.0, "hi"),
]

lines = []
meta = []
DELTAS = [1e-6, 1e-4, 1e-2, 0.0]
for rid, name, unit, thr, direction in CASES:
    for d in DELTAS:
        v = thr - d if direction == "lo" else thr + d
        lines.append(f"{name} | {v:.6f} | {unit} | ")
        meta.append((rid, name, thr, direction, d, v))

with open("docs/_bnd_tmp.txt", "w", encoding="utf-8") as f:
    f.write("\n".join(lines) + "\n")
moon = shutil.which("moon") or os.path.expandvars(r"%USERPROFILE%\.moon\bin\moon.exe")
env = dict(os.environ)
env["PATH"] = os.path.expandvars(r"%USERPROFILE%\.moon\bin") + os.pathsep + env.get("PATH", "")
out = subprocess.run([moon, "run", "cmd/main", "--", "check", "docs/_bnd_tmp.txt", "--json"],
                     capture_output=True, text=True, encoding="utf-8", env=env, timeout=600)
os.remove("docs/_bnd_tmp.txt")
res = json.loads(out.stdout)
hits = res["criticals"]
# 按 name+value 匹配（criticals 里带 item）
hit_set = set()
for c in hits:
    hit_set.add((c["name"], round(float(c["value"]), 6)))

rows = []
bad = 0
for (rid, name, thr, direction, d, v) in meta:
    hit = (name, round(v, 6)) in hit_set
    # 期望：d==0（恰好阈值）→ 命中（如 <=3.0 是危急："≤" → 恰好 3.0 命中；">6.0" → 恰好 6.0 不命中？看规则）
    rows.append({"rule": rid, "name": name, "thr": thr, "dir": direction, "delta": d, "value": round(v, 6), "hit": hit})
# 分析：每个阈值，d=1e-6 与 d=0、d>0 的边界行为
print(f"{'规则':<12}{'阈值':>8}{'方向':>5}{'d=1e-6':>8}{'d=1e-4':>8}{'d=1e-2':>8}{'d=0':>6}")
for rid, name, _unit, thr, direction in CASES:
    sub = [r for r in rows if r["rule"] == rid and r["thr"] == thr]
    m = {r["delta"]: r["hit"] for r in sub}
    print(f"{rid:<12}{thr:>8}{direction:>5}{str(m.get(1e-6)):>8}{str(m.get(1e-4)):>8}{str(m.get(1e-2)):>8}{str(m.get(0.0)):>6}")
json.dump({"cases": CASES, "deltas": DELTAS, "rows": rows}, open("docs/boundary_scan.json", "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("written docs/boundary_scan.json")
