#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""UCI 肝病数据集筛查：BUPA liver disorders（345）+ ILPD（583）。

- BUPA（id=60）：mcv/alkphos/sgpt/sgot/gammagt（ALP/ALT/AST/GGT 等，单位 U/L 与 fL）
- ILPD（id=225）：Age, Gender, TB, DB, Alkphos, Sgpt, Sgot, TP, ALB, A/G, class
  · TB/DB mg/dL（×17.1 → μmol/L），ALB/TP g/dL（×10 → g/L），ALP/ALT/AST U/L
输出：docs/liver_screen.json
"""
import json
import os
import shutil
import subprocess
import numpy as np
import pandas as pd

os.chdir(os.path.dirname(os.path.abspath(__file__)) + "/..")
moon = shutil.which("moon") or os.path.expandvars(r"%USERPROFILE%\.moon\bin\moon.exe")
env = dict(os.environ)
env["PATH"] = os.path.expandvars(r"%USERPROFILE%\.moon\bin") + os.pathsep + env.get("PATH", "")


def run_check(lines):
    p = "docs/_liver_tmp.txt"
    with open(p, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    out = subprocess.run([moon, "run", "cmd/main", "--", "check", p, "--json"],
                         capture_output=True, text=True, encoding="utf-8", env=env, timeout=600)
    os.remove(p)
    return json.loads(out.stdout)


def stat(res, tag):
    items, crit, ver = res["items"], res["criticals"], res["verifies"]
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
    print(f"\n[{tag}] 条目 {len(items)}，危急值 {len(crit)}，需核实 {len(ver)}")
    for k, v in per.items():
        print(f"  {k:<12} n={v['n']:<5} 危急={v['critical']:<4} 高={v['high']:<4} 低={v['low']:<4}")
    if ver:
        print("  需核实示例:", ver[:5])
    return {"n_items": len(items), "n_critical": len(crit), "n_verify": len(ver), "per_analyte": per}


# ---- BUPA ----
b = pd.read_csv("docs/bupa_sample.data", names=["mcv", "alkphos", "sgpt", "sgot", "gammagt", "drinks", "selector"])
lines = []
for _, r in b.iterrows():
    lines.append(f"碱性磷酸酶 | {r['alkphos']} | U/L | ")
    lines.append(f"谷丙转氨酶 | {r['sgpt']} | U/L | ")
    lines.append(f"谷草转氨酶 | {r['sgot']} | U/L | ")
    lines.append(f"γ-谷氨酰基转移酶 | {r['gammagt']} | U/L | ")
bua = stat(run_check(lines), "BUPA 345 × 4（ALP/ALT/AST/GGT）")

# ---- ILPD ----
i = pd.read_csv("docs/ilpd_sample.csv", header=None,
                names=["age", "gender", "TB", "DB", "Alkphos", "Sgpt", "Sgot", "TP", "ALB", "AG", "class"])
lines = []
for _, r in i.iterrows():
    lines.append(f"总胆红素 | {r['TB']} | mg/dL | ")
    lines.append(f"碱性磷酸酶 | {r['Alkphos']} | U/L | ")
    lines.append(f"谷丙转氨酶 | {r['Sgpt']} | U/L | ")
    lines.append(f"谷草转氨酶 | {r['Sgot']} | U/L | ")
    lines.append(f"总蛋白 | {r['TP']} | g/dL | ")
    lines.append(f"白蛋白 | {r['ALB']} | g/dL | ")
il = stat(run_check(lines), "ILPD 583 × 6（TB/ALP/ALT/AST/TP/ALB，含 mg/dL、g/dL 换算）")

json.dump({"bupa": {"source": "UCI id=60 (CC BY 4.0)", "n_rows": len(b), **bua},
           "ilpd": {"source": "UCI id=225 (CC BY 4.0)", "n_rows": len(i), **il}},
          open("docs/liver_screen.json", "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("\nwritten docs/liver_screen.json")
