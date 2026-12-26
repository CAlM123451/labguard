#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""UCI Hepatitis（155 例，CC BY 4.0）：ASG（ALT? 实为 SGOT/SGPT 的 sgot 列 ast）+ bili + alb + protime。

列：class, age, sex, steroid, antiviral, fatigue, malaise, anorexia, liver_big, liver_firm,
    spleen_palpable, spiders, ascites, varices, bili(mg/dL), alk(U/L), ast(U/L), alb(g/dL), protime(s), histology
（该数据集只给 sgot=AST，没有 ALT；alk=碱性磷酸酶）
输出：docs/hepatitis_screen.json
"""
import json
import os
import shutil
import subprocess
import numpy as np
import pandas as pd

os.chdir(os.path.dirname(os.path.abspath(__file__)) + "/..")
COLS = ["class", "age", "sex", "steroid", "antiviral", "fatigue", "malaise", "anorexia", "liver_big",
        "liver_firm", "spleen_palpable", "spiders", "ascites", "varices", "bili", "alk", "ast",
        "alb", "protime", "histology"]
d = pd.read_csv("docs/hepatitis_sample.data", header=None, names=COLS)
lines, n_used = [], 0
for _, r in d.iterrows():
    for col, name, unit in [("bili", "总胆红素", "mg/dL"), ("alk", "碱性磷酸酶", "U/L"),
                            ("ast", "谷草转氨酶", "U/L"), ("alb", "白蛋白", "g/dL")]:
        v = str(r[col]).strip()
        if v in ("", "?"):
            continue
        lines.append(f"{name} | {v} | {unit} | ")
        n_used += 1
with open("docs/_hep_tmp.txt", "w", encoding="utf-8") as f:
    f.write("\n".join(lines) + "\n")
moon = shutil.which("moon") or os.path.expandvars(r"%USERPROFILE%\.moon\bin\moon.exe")
env = dict(os.environ)
env["PATH"] = os.path.expandvars(r"%USERPROFILE%\.moon\bin") + os.pathsep + env.get("PATH", "")
out = subprocess.run([moon, "run", "cmd/main", "--", "check", "docs/_hep_tmp.txt", "--json"],
                     capture_output=True, text=True, encoding="utf-8", env=env, timeout=600)
os.remove("docs/_hep_tmp.txt")
res = json.loads(out.stdout)
items, crit, ver = res["items"], res["criticals"], res["verifies"]
print(f"Hepatitis 155 例 → {len(items)} 条；危急值 {len(crit)}；需核实 {len(ver)}")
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
for k, v in per.items():
    print(f"  {k:<10} n={v['n']:<4} 危急={v['critical']:<3} 高={v['high']:<3} 低={v['low']:<3}")
print("危急示例:", [(c["name"], c["value"], c["unit"], c["reason"][:26]) for c in crit[:8]])
json.dump({"source": "UCI id=46 (CC BY 4.0)", "n_rows": len(d), "n_items": len(items),
           "n_critical": len(crit), "n_verify": len(ver), "per_analyte": per},
          open("docs/hepatitis_screen.json", "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("written docs/hepatitis_screen.json")
