#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""单位/全角/BUN 口径扫描（2026-12-30 第十批新增）。

目标：把「单位写法 × 名称写法」的组合批量喂给 labguard CLI（`check --json`），
逐条核对「是否命中危急值 / 是否需核实」，抓「漏报/误报」。

分 4 组：
  A 全角：全角数字/全角单位/全角名称 → 应正常判定（旧版会漏报或需核实）
  B 红细胞 ×10^6/μL 与 10^6/μL 与 /μL：前两者数值不变，/μL ÷1e6
  C BUN / 尿素氮 mg/dL：按尿素氮口径 ÷2.8（旧版当尿素 ÷6 → 4.0 mg/dL 误报危急值）
  D 易混名/比值/经皮/粪便：应返回未命中（不报危急值、不报需核实）

用法：python scripts/unit_scan.py
退出码：0 全部符合期望；1 有不符合。
输出：docs/unit_scan.json
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile

# Windows 中文 console 默认 GBK，遇到 ×10⁶/μL 等上标会在打印阶段崩溃。
# 输出编码与判定逻辑解耦：统一 UTF-8，无法显示的字符才替换，不让扫描误失败。
if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    sys.stderr.reconfigure(encoding="utf-8", errors="replace")

os.chdir(os.path.dirname(os.path.abspath(__file__)) + "/..")
os.environ["PATH"] = (
    os.path.expandvars(r"%USERPROFILE%\.moon\bin") + os.pathsep + os.environ.get("PATH", "")
)
MOON = shutil.which("moon") or os.path.expandvars(r"%USERPROFILE%\.moon\bin\moon.exe")

# (组, 名称, 值, 单位, 期望)  期望：'hit:<rule_id>' / 'none' / 'verify'
CASES = [
    # A 全角
    ("A", "血钾", "６.８", "ｍｍｏｌ／Ｌ", "hit:potassium"),
    ("A", "血钾", "４.０", "ｍｍｏｌ／Ｌ", "none"),
    ("A", "血红蛋白", "55", "ｇ／Ｌ", "hit:hemoglobin"),
    ("A", "红细胞压积", "65", "％", "hit:hematocrit"),
    ("A", "ＡＬＴ", "1200", "U/L", "hit:alt"),
    ("A", "肌酐", "900", "ｕｍｏｌ／Ｌ", "hit:creatinine"),
    # B 红细胞单位
    ("B", "红细胞", "5.0", "×10^6/μL", "none"),
    ("B", "红细胞", "5.0", "×10⁶/μL", "none"),
    ("B", "红细胞", "1.8", "×10^6/μL", "hit:rbc"),
    ("B", "红细胞", "5000000", "/μL", "none"),
    ("B", "红细胞", "1800000", "/μL", "hit:rbc"),
    ("B", "红细胞", "5.0", "×10¹²/L", "none"),
    # C BUN
    ("C", "BUN", "4.0", "mg/dL", "none"),
    ("C", "尿素氮", "4.0", "mg/dL", "none"),
    ("C", "BUN", "90", "mg/dL", "hit:urea"),
    ("C", "尿素", "4.0", "mg/dL", "hit:urea"),
    ("C", "尿素", "40", "mg/dL", "none"),
    ("C", "BUN", "5.0", "mmol/L", "none"),
    # D 易混名 / 比值 / 经皮 / 粪便
    ("D", "乳酸／丙酮酸", "20", "", "none"),
    ("D", "乳酸：丙酮酸", "20", "", "none"),
    ("D", "白蛋白:球蛋白", "0.8", "", "none"),
    ("D", "白球比", "0.8", "", "none"),
    ("D", "经皮氧分压", "30", "mmHg", "none"),
    ("D", "经皮二氧化碳分压", "80", "mmHg", "none"),
    ("D", "粪便白细胞", "20", "/uL", "none"),
    ("D", "粪便隐血血红蛋白", "55", "g/L", "none"),
    ("D", "有核红细胞", "5", "/100WBC", "none"),
    ("D", "葡萄糖-6-磷酸脱氢酶", "1", "U/L", "none"),
    ("D", "纤维蛋白原降解产物", "20", "mg/L", "none"),
    ("D", "磷脂", "20", "mmol/L", "none"),
    ("D", "高敏肌钙蛋白", "1.0", "ng/mL", "verify"),  # 缺参考上限 → 需核实
]


def main():
    lines = []
    for _g, name, val, unit, _exp in CASES:
        lines.append(f"{name} | {val} | {unit} | ")
    fd, path = tempfile.mkstemp(suffix=".txt", text=True)
    os.close(fd)
    with open(path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    try:
        out = subprocess.run(
            [MOON, "run", "cmd/main", "--", "check", path, "--json"],
            capture_output=True, text=True, encoding="utf-8", timeout=600,
        )
        res = json.loads(out.stdout)
    finally:
        os.unlink(path)

    hits = {}
    for c in res.get("criticals", []):
        hits.setdefault((c["name"], c["value"], c["unit"]), c.get("rule_id"))
    verify_msgs = res.get("verifies", [])
    verify_items = set()
    for v in verify_msgs:
        for it in res.get("items", []):
            key = (it["name"], it["value"], it["unit"])
            # 两种 verify 文案：单位不匹配（含「单位「X」」）或 缺参考上限（以规则 label 开头）
            unit_mismatch = it["unit"] != "" and ("「" + it["unit"] + "」") in v
            missing_range = v.startswith("肌钙蛋白") and "肌钙蛋白" in it["name"]
            if unit_mismatch or missing_range:
                verify_items.add(key)

    rows = []
    bad = 0
    for g, name, val, unit, exp in CASES:
        key = (name, val, unit)
        rid = hits.get(key)
        actual = "none"
        if rid:
            actual = "hit:" + rid
        elif key in verify_items:
            actual = "verify"
        ok = actual == exp
        if not ok:
            bad += 1
        rows.append({"group": g, "name": name, "value": val, "unit": unit,
                     "expected": exp, "actual": actual, "ok": ok})
    print(f"{'g':<3}{'name':<16}{'value':<10}{'unit':<12}{'expected':<18}{'actual':<18}{'ok':<5}")
    for r in rows:
        print(f"{r['group']:<3}{r['name']:<16}{r['value']:<10}{r['unit']:<12}{r['expected']:<18}{r['actual']:<18}{str(r['ok']):<5}")
    print(f"total {len(rows)}, ok {len(rows) - bad}, bad {bad}")
    json.dump({"n": len(rows), "n_bad": bad, "rows": rows},
              open("docs/unit_scan.json", "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("written docs/unit_scan.json")
    return 0 if bad == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
