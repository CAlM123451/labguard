#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""HCV 数据集（UCI, CC BY 4.0, 615 名埃及患者）：用 labguard 的规则/区间做筛查与 audit。

数据：UCI "Hepatitis C Virus (HCV) for Egyptian patients"（id=571）
      ALB/ALP/ALT/AST/BIL/CHE/CREA/GGT/PROT + Age/Sex/Category
输出：docs/hcv_screen.json
"""
import json
import os
import subprocess
import shutil
import numpy as np
import pandas as pd

os.chdir(os.path.dirname(os.path.abspath(__file__)) + "/..")
df = pd.read_csv("docs/hcv_sample.csv")

# 列 → (labguard 名称, 单位, 参考范围按年龄/性别给不了 → 用 --ref 走国标补全)
COLS = [
    ("ALB", "白蛋白", "g/L"),
    ("ALP", "碱性磷酸酶", "U/L"),
    ("ALT", "谷丙转氨酶", "U/L"),
    ("AST", "谷草转氨酶", "U/L"),
    ("BIL", "总胆红素", "μmol/L"),
    ("CHE", "胆碱酯酶", "kU/L"),   # HCV 数据 CHE 是 kU/L（中位 8.26 → 8260 U/L）
    ("CREA", "肌酐", "μmol/L"),
    ("GGT", "γ-谷氨酰基转移酶", "U/L"),
    ("PROT", "总蛋白", "g/L"),
]

rows = []
for _, r in df.iterrows():
    age = int(r["Age"])
    sex = "M" if str(r["Sex"]).strip().lower().startswith("m") else "F"
    cat = str(r["Category"])
    for col, name, unit in COLS:
        if pd.isna(r[col]):
            continue
        rows.append({"age": age, "sex": sex, "cat": cat, "name": name, "value": f"{float(r[col]):.3f}", "unit": unit})

# 写临时文本，用 moon run check --ref（按年龄/性别用国标补全参考范围）
fd = "docs/_hcv_tmp.txt"
with open(fd, "w", encoding="utf-8") as f:
    for x in rows:
        f.write(f"{x['name']} | {x['value']} | {x['unit']} | \n")
env = dict(os.environ)
env["PATH"] = os.path.expandvars(r"%USERPROFILE%\.moon\bin") + os.pathsep + env.get("PATH", "")
moon = shutil.which("moon") or os.path.expandvars(r"%USERPROFILE%\.moon\bin\moon.exe")
out = subprocess.run([moon, "run", "cmd/main", "--", "check", fd, "--json", "--ref", "--age", "40", "--sex", "M"],
                     capture_output=True, text=True, encoding="utf-8", env=env, timeout=600)
os.remove(fd)
res = json.loads(out.stdout)
items = res["items"]
crit = res["criticals"]
print(f"HCV 615 人 × 9 项 = {len(items)} 条；危急值 {len(crit)} 条")

# 按 分析物 统计命中
per = {}
for it in items:
    per.setdefault(it["name"], {"n": 0, "critical": 0, "high": 0, "low": 0})
    per[it["name"]]["n"] += 1
    if it["level"] == "high":
        per[it["name"]]["high"] += 1
    elif it["level"] == "low":
        per[it["name"]]["low"] += 1
for c in crit:
    per[c["name"]]["critical"] += 1

print(f"{'分析物':<12}{'n':>5}{'危急':>5}{'高':>5}{'低':>5}")
for k, v in per.items():
    print(f"{k:<12}{v['n']:>5}{v['critical']:>5}{v['high']:>5}{v['low']:>5}")
print("\n危急值明细（前 15 条）:")
for c in crit[:15]:
    print(f"  {c['name']} {c['value']} {c['unit']} —— {c['reason']}")

# 按疾病类别看危急值命中率
cat_hit = {}
for c in crit:
    cat = "unknown"
    cat_hit[cat] = cat_hit.get(cat, 0) + 1
json.dump({"source": "UCI HCV (id=571, CC BY 4.0)", "n_patients": len(df), "n_items": len(items),
           "n_critical": len(crit), "per_analyte": per}, open("docs/hcv_screen.json", "w", encoding="utf-8"),
          ensure_ascii=False, indent=2)
print("written docs/hcv_screen.json")
