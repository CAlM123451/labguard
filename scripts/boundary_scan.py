#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""B. 边界扫描（对抗样本）：在「阈值临界点附近」构造检验值，验证规则边界是否精确。

对每条规则的每个边界（如血钾 3.0 / 6.0），在边界外侧取极小量（±1e-6 / ±1e-4 / ±1e-2）
以及「恰好等于阈值」（d=0），用 labguard 的 assess_critical 判断：
  - d>0（外侧）→ 必须命中；
  - d=0（恰好阈值）→ 看规则 desc 写的开闭：写 "≤"/"≥" 的必须命中，写 "<"/">" 的必须不命中。
脚本会逐条比对并把不一致列出，有不一致时退出码为 1（可在 CI 里当回归用）。
输出：docs/boundary_scan.json
"""
import json
import os
import shutil
import subprocess
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)) + "/..")
# 规则：(id, 名称, 单位, 阈值, 方向 "lo"/"hi", 开闭 "le"/"ge" 表示闭区间，"lt"/"gt" 表示开区间)
# 开闭必须与 critical.mbt 的 desc 写法一致（≤ / ≥ 为闭，< / > 为开）。
CASES = [
    ("potassium", "血钾", "mmol/L", 3.0, "lo", "lt"),
    ("potassium", "血钾", "mmol/L", 6.0, "hi", "gt"),
    ("sodium", "血钠", "mmol/L", 120.0, "lo", "lt"),
    ("sodium", "血钠", "mmol/L", 160.0, "hi", "gt"),
    ("glucose", "血糖", "mmol/L", 2.8, "lo", "lt"),
    ("glucose", "血糖", "mmol/L", 22.2, "hi", "gt"),
    ("calcium", "总钙", "mmol/L", 1.5, "lo", "lt"),
    ("calcium", "总钙", "mmol/L", 3.5, "hi", "gt"),
    ("creatinine", "肌酐", "μmol/L", 707.0, "hi", "gt"),
    ("alt", "谷丙转氨酶", "U/L", 1000.0, "hi", "ge"),
    ("ast", "谷草转氨酶", "U/L", 1000.0, "hi", "ge"),
    ("wbc", "白细胞", "10^9/L", 2.0, "lo", "lt"),
    ("wbc", "白细胞", "10^9/L", 30.0, "hi", "gt"),
    ("hemoglobin", "血红蛋白", "g/L", 60.0, "lo", "lt"),
    ("platelet", "血小板", "10^9/L", 30.0, "lo", "lt"),
    ("inr", "INR", "", 3.0, "hi", "gt"),
    # 第八批（2026-12-29）：新增 2 条 + 修复 ≤ 边界的 3 条
    ("triglyceride", "甘油三酯", "mmol/L", 11.3, "hi", "ge"),
    ("anc", "中性粒细胞绝对值", "10^9/L", 0.5, "lo", "lt"),
    ("hematocrit", "红细胞压积", "%", 20.0, "lo", "le"),
    ("hematocrit", "红细胞压积", "%", 60.0, "hi", "ge"),
    ("rbc", "红细胞", "10^12/L", 2.0, "lo", "le"),
    ("rbc", "红细胞", "10^12/L", 6.6, "hi", "ge"),
    ("pt", "凝血酶原时间", "s", 8.0, "lo", "le"),
    ("pt", "凝血酶原时间", "s", 30.0, "hi", "ge"),
    # 第十批（2026-12-30）：补齐阈值型规则 → 42 条规则里 41 条（59 阈值）；
    # 唯一没扫的是 troponin（阈值 = 参考上限 ×5，依赖每条输入的参考范围，不适用固定阈值）
    # 新增 17 条规则共 35 个阈值（单阈值 high/low 只需一侧）
    ("lactate", "乳酸", "mmol/L", 4.0, "hi", "gt"),
    ("ammonia", "血氨", "μmol/L", 100.0, "hi", "gt"),
    ("bilirubin", "总胆红素", "μmol/L", 342.0, "hi", "gt"),
    ("ck", "肌酸激酶", "U/L", 1000.0, "hi", "gt"),
    ("amylase", "淀粉酶", "U/L", 1000.0, "hi", "gt"),
    ("d_dimer", "D-二聚体", "mg/L", 10.0, "hi", "gt"),
    ("fibrinogen", "纤维蛋白原", "g/L", 0.8, "lo", "lt"),
    ("aptt", "APTT", "s", 150.0, "hi", "gt"),
    ("pao2", "PaO2", "mmHg", 40.0, "lo", "lt"),
    ("paco2", "PaCO2", "mmHg", 20.0, "lo", "lt"),
    ("paco2", "PaCO2", "mmHg", 70.0, "hi", "gt"),
    ("ph", "动脉血气 pH", "", 7.20, "lo", "lt"),
    ("ph", "动脉血气 pH", "", 7.60, "hi", "gt"),
    ("procalcitonin", "降钙素原", "ng/mL", 10.0, "hi", "ge"),
    ("nt_probnp", "NT-proBNP", "pg/mL", 1000.0, "hi", "ge"),
    ("myoglobin", "肌红蛋白", "ng/mL", 500.0, "hi", "ge"),
    ("ckmb", "肌酸激酶同工酶", "U/L", 100.0, "hi", "ge"),
    ("uric_acid", "尿酸", "μmol/L", 900.0, "hi", "ge"),
    ("cholinesterase", "胆碱酯酶", "U/L", 2500.0, "lo", "le"),
    ("total_protein", "总蛋白", "g/L", 30.0, "lo", "le"),
    ("total_protein", "总蛋白", "g/L", 100.0, "hi", "ge"),
    ("albumin", "白蛋白", "g/L", 20.0, "lo", "le"),
    ("albumin", "白蛋白", "g/L", 80.0, "hi", "ge"),
    ("urea", "尿素", "mmol/L", 1.1, "lo", "le"),
    ("urea", "尿素", "mmol/L", 28.6, "hi", "ge"),
    ("ionized_calcium", "离子钙", "mmol/L", 0.75, "lo", "le"),
    ("ionized_calcium", "离子钙", "mmol/L", 1.65, "hi", "ge"),
    ("bicarbonate", "碳酸氢盐", "mmol/L", 10.0, "lo", "le"),
    ("bicarbonate", "碳酸氢盐", "mmol/L", 35.0, "hi", "ge"),
    ("chloride", "血氯", "mmol/L", 80.0, "lo", "le"),
    ("chloride", "血氯", "mmol/L", 120.0, "hi", "ge"),
    ("magnesium", "血镁", "mmol/L", 0.4, "lo", "le"),
    ("magnesium", "血镁", "mmol/L", 3.0, "hi", "ge"),
    ("phosphorus", "无机磷", "mmol/L", 0.3, "lo", "le"),
    ("phosphorus", "无机磷", "mmol/L", 2.58, "hi", "ge"),
]

lines = []
meta = []
DELTAS = [1e-6, 1e-4, 1e-2, 0.0]
for rid, name, unit, thr, direction, op in CASES:
    for d in DELTAS:
        v = thr - d if direction == "lo" else thr + d
        lines.append(f"{name} | {v:.6f} | {unit} | ")
        meta.append((rid, name, thr, direction, op, d, v))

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
mismatches = []
for (rid, name, thr, direction, op, d, v) in meta:
    hit = (name, round(v, 6)) in hit_set
    # 期望：d>0（外侧）必命中；d==0 时闭区间（le/ge）命中、开区间（lt/gt）不命中
    expected = True if d > 0 else op in ("le", "ge")
    ok = hit == expected
    rows.append({"rule": rid, "name": name, "thr": thr, "dir": direction, "op": op,
                 "delta": d, "value": round(v, 6), "hit": hit, "expected": expected, "ok": ok})
    if not ok:
        mismatches.append((rid, name, thr, direction, op, d, v, hit, expected))

print(f"{'规则':<12}{'阈值':>8}{'方向':>5}{'开闭':>5}{'d=1e-6':>8}{'d=1e-4':>8}{'d=1e-2':>8}{'d=0':>6}{'期望':>6}{'ok':>5}")
for rid, name, _unit, thr, direction, op in CASES:
    sub = [r for r in rows if r["rule"] == rid and r["thr"] == thr]
    m = {r["delta"]: r["hit"] for r in sub}
    exp0 = op in ("le", "ge")
    ok = all(r["ok"] for r in sub)
    print(f"{rid:<12}{thr:>8}{direction:>5}{op:>5}{str(m.get(1e-6)):>8}{str(m.get(1e-4)):>8}{str(m.get(1e-2)):>8}{str(m.get(0.0)):>6}{str(exp0):>6}{str(ok):>5}")
json.dump({"cases": CASES, "deltas": DELTAS, "n_thresholds": len(CASES),
           "n_points": len(rows), "n_mismatch": len(mismatches), "rows": rows},
          open("docs/boundary_scan.json", "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print(f"written docs/boundary_scan.json  ({len(CASES)} thresholds, {len(rows)} points, {len(mismatches)} mismatch)")
if mismatches:
    for x in mismatches:
        print("  MISMATCH:", x)
    sys.exit(1)
