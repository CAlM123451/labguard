#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""UCI Chronic Kidney Disease（400 例, CC BY 4.0）：labguard 筛查 + 按 class(ckd/notckd) 对比。

数据：docs/ckd_sample.arff（UCI id=336）
字段：age,bp,sg,al,su,rbc,pc,pcc,ba,bgr,bu,sc,sod,pot,hemo,pcv,wbcc,rbcc,...,class
"""
import json
import os
import shutil
import subprocess
import numpy as np
import pandas as pd

os.chdir(os.path.dirname(os.path.abspath(__file__)) + "/..")

ATTRS = ["age", "bp", "sg", "al", "su", "rbc", "pc", "pcc", "ba", "bgr", "bu", "sc", "sod", "pot",
         "hemo", "pcv", "wbcc", "rbcc", "htn", "dm", "cad", "appet", "pe", "ane", "class"]


def load_arff(path):
    rows = []
    with open(path, encoding="utf-8", errors="ignore") as f:
        in_data = False
        for line in f:
            line = line.strip()
            if line.lower().startswith("@data"):
                in_data = True
                continue
            if in_data and line and not line.startswith("%"):
                parts = [x.strip() for x in line.split(",")]
                if len(parts) < len(ATTRS):
                    parts += [""] * (len(ATTRS) - len(parts))
                rows.append(dict(zip(ATTRS, parts[:len(ATTRS)])))
    return rows


rows = load_arff("docs/ckd_sample.arff")
print("加载 CKD 行数:", len(rows))

# 映射到 labguard（注意单位：sc/bu/bgr 是 mg/dL，sod/pot 是 mEq/L，hemo g/dL，pcv %，wbcc cells/cumm→/uL，rbcc millions/cmm→10^12/L）
MAP = [
    ("sc", "肌酐", "mg/dL", 1.0),
    ("bu", "尿素", "mg/dL", 1.0),
    ("bgr", "血糖", "mg/dL", 1.0),
    ("sod", "血清钠", "mEq/L", 1.0),
    ("pot", "血清钾", "mEq/L", 1.0),
    ("hemo", "血红蛋白", "g/dL", 1.0),
    ("pcv", "红细胞压积", "%", 1.0),
    ("wbcc", "白细胞", "/uL", 1.0),
    ("rbcc", "红细胞", "million/uL", 1.0),
]

lines, meta = [], []
for r in rows:
    for k, name, unit, _ in MAP:
        v = r[k].strip()
        if v in ("", "?"):
            continue
        lines.append(f"{name} | {v} | {unit} | ")
        meta.append((name, r["class"]))

with open("docs/_ckd_tmp.txt", "w", encoding="utf-8") as f:
    f.write("\n".join(lines) + "\n")
moon = shutil.which("moon") or os.path.expandvars(r"%USERPROFILE%\.moon\bin\moon.exe")
env = dict(os.environ)
env["PATH"] = os.path.expandvars(r"%USERPROFILE%\.moon\bin") + os.pathsep + env.get("PATH", "")
out = subprocess.run([moon, "run", "cmd/main", "--", "check", "docs/_ckd_tmp.txt", "--json"],
                     capture_output=True, text=True, encoding="utf-8", env=env, timeout=600)
os.remove("docs/_ckd_tmp.txt")
res = json.loads(out.stdout)
items = res["items"]
crit = res["criticals"]
ver = res["verifies"]
print(f"条目 {len(items)}，危急值 {len(crit)}，需核实 {len(ver)}")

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
print(f"{'分析物':<10}{'n':>5}{'危急':>5}{'高':>5}{'低':>5}")
for k, v in per.items():
    print(f"{k:<10}{v['n']:>5}{v['critical']:>5}{v['high']:>5}{v['low']:>5}")
print("危急值前 12 条:")
for c in crit[:12]:
    print(f"  {c['name']} {c['value']} {c['unit']} —— {c['reason']}")
json.dump({"source": "UCI CKD (id=336, CC BY 4.0)", "n_rows": len(rows), "n_items": len(items),
           "n_critical": len(crit), "n_verify": len(ver), "per_analyte": per},
          open("docs/ckd_screen.json", "w", encoding="utf-8"), ensure_ascii=False, indent=2)
print("written docs/ckd_screen.json")
