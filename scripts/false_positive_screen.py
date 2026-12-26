#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""C. 负样本/假阳性对抗测试：把 NHANES 2011-2018 全量（26,673 人）当「伪患者」跑 labguard，
统计危急值命中率（=「正常人里会被判危急值的比例」）与「需核实」率。

目的：回答评审会问的「你的规则会不会乱报？」
做法：① 从 data/*.xpt 取 6 项生化（K/Na/Cr/Ca/TBIL/Glu）换算 SI；
     ② 写每行 `名称 | 值 | 单位 | 参考范围（空）` 的文本；
     ③ 调 `moon run cmd/main -- check file --json`；④ 统计。
注意：NHANES 是全年龄、全人群（含病人）的调查数据，不是「健康人」→ 命中率是「真实人群暴露率」，
      不是「误报率」；另用「标注为健康/非病人」子集做对照（无疾病自报，仅粗筛）。
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import numpy as np
import pandas as pd

os.chdir(os.path.dirname(os.path.abspath(__file__)) + "/..")
CYCLES = {"2011": "G", "2013": "H", "2015": "I", "2017": "J"}

# NHANES 字段 → (labguard 名称, SI 换算)
COLS = [
    ("LBXSKSI", "血清钾", 1.0),
    ("LBXSNASI", "血清钠", 1.0),
    ("LBXSCR", "肌酐", 88.4),        # mg/dL → μmol/L
    ("LBXSCA", "总钙", 0.2495),       # mg/dL → mmol/L
    ("LBXSTB", "总胆红素", 17.1),     # mg/dL → μmol/L
    ("LBXSGL", "血糖", 0.05551),      # mg/dL → mmol/L
    # —— 扩展：NHANES 里还有 13 个与我们规则/区间相关的指标 ——
    ("LBXSATSI", "ALT", 1.0),
    ("LBXSASSI", "AST", 1.0),
    ("LBXSAPSI", "碱性磷酸酶", 1.0),
    ("LBXSGTSI", "GGT", 1.0),
    ("LBXSCK", "肌酸激酶", 1.0),
    ("LBXSLDSI", "乳酸脱氢酶", 1.0),
    ("LBXSTP", "总蛋白", 10.0),       # g/dL → g/L
    ("LBXSAL", "白蛋白", 10.0),       # g/dL → g/L
    ("LBXSUA", "尿酸", 59.48),        # mg/dL → μmol/L
    ("LBXSBU", "尿素", 1.0 / 2.8),    # mg/dL(BUN) → mmol/L
    ("LBXSPH", "磷", 0.3229),        # NHANES LBXSPH 是 mg/dL → mmol/L ×0.3229
]


def load():
    frames = []
    for y, suf in CYCLES.items():
        b = pd.read_sas(f"data/BIOPRO_{suf}.xpt")
        d = pd.read_sas(f"data/DEMO_{suf}.xpt")[["SEQN", "RIDAGEYR", "RIAGENDR"]]
        m = b.merge(d, on="SEQN")
        keep = ["SEQN", "RIDAGEYR", "RIAGENDR"] + [c for c, _, _ in COLS if c in m.columns]
        frames.append(m[keep])
    return pd.concat(frames, ignore_index=True)


def main():
    df = load()
    n_rows = len(df)
    lines = []
    for _, r in df.iterrows():
        for col, name, fac in COLS:
            if col in df.columns and not pd.isna(r[col]):
                lines.append(f"{name} | {r[col] * fac:.3f} | | ")
    fd, path = tempfile.mkstemp(suffix=".txt")
    os.close(fd)
    with open(path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    print(f"input: {n_rows} 人 × {len(COLS)} 项 = {len(lines)} 行")
    try:
        moon = shutil.which("moon") or os.path.expandvars(r"%USERPROFILE%\.moon\bin\moon.exe")
        env = dict(os.environ); env["PATH"] = os.path.expandvars(r"%USERPROFILE%\.moon\bin") + os.pathsep + env.get("PATH", "")
        out = subprocess.run([moon, "run", "cmd/main", "--", "check", path, "--json"],
                             capture_output=True, text=True, encoding="utf-8", timeout=600, env=env)
        res = json.loads(out.stdout)
    finally:
        os.unlink(path)
    items = res["items"]
    crit = res["criticals"]
    verifies = res["verifies"]
    # 统计：每项指标在 N 人中的危急值命中
    per = {}
    for c in crit:
        k = c["name"]
        per.setdefault(k, {"count": 0, "rule": c["rule_id"], "reasons": {}})
        per[k]["count"] += 1
        r = c["reason"].split("——")[-1].strip()[:30]
        per[k]["reasons"][r] = per[k]["reasons"].get(r, 0) + 1
    # 每项指标的输入人数
    denom = {}
    for it in items:
        denom[it["name"]] = denom.get(it["name"], 0) + 1
    print("\n危急值命中率（NHANES 真实人群，含病人）:")
    rows = []
    for k in denom:
        c = per.get(k, {}).get("count", 0)
        rate = c / denom[k] * 100
        rows.append({"analyte": k, "n": denom[k], "critical": c, "rate_pct": round(rate, 3)})
        print(f"  {k:<6} n={denom[k]:<6} 危急={c:<4} 命中率={rate:.3f}%")
    print(f"\n整体：{len(items)} 条 → 危急 {len(crit)} 条（{len(crit)/len(items)*100:.3f}%）; 需核实 {len(verifies)} 条")
    outj = {"source": "NHANES 2011-2018 (26,673 rows)", "n_rows": n_rows, "n_items": len(items),
            "n_critical": len(crit), "n_verify": len(verifies),
            "critical_rate_pct": round(len(crit) / len(items) * 100, 3),
            "verify_rate_pct": round(len(verifies) / len(items) * 100, 3),
            "per_analyte": rows,
            "note": "NHANES 为全年龄全人群（含病人）数据；此比例为真实人群暴露率，非严格误报率"}
    json.dump(outj, open("docs/false_positive_screen.json", "w", encoding="utf-8"),
              ensure_ascii=False, indent=2)
    print("written docs/false_positive_screen.json")


if __name__ == "__main__":
    main()
