#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""独立对拍：用 Python 参考实现与 labguard CLI 的 JSON 输出逐条比对。

思路：随机生成 N 组（检验名/值/单位/参考范围），分别由
  ① 本脚本里的 Python 参考实现（独立重写，不引用 MoonBit 代码）
  ② `moon run cmd/main -- check <file> --json`
计算「低/正常/高」与「是否命中危急值」，逐条比对。

用法：
  python scripts/cross_check.py [N]        # 默认 N=300
退出码：0 全部一致；1 有差异（打印前 10 条差异）。
"""
import json
import random
import subprocess
import sys
import tempfile
import os

random.seed(20261225)

# ---------- Python 参考实现 ----------
# 规则表：name 判定、单位换算（标准单位）、阈值函数、危急值判定
RULES = {
    "血钾": {
        "names": ["血钾", "血清钾", "钾", "钾离子", "K", "K+"],
        "std": "mmol/L",
        "unit": {"": 1.0, "mmol/l": 1.0, "meq/l": 1.0, "mg/dl": 1 / 3.91},
        "critical": lambda v: v < 3.0 or v > 6.0,
    },
    "血钠": {
        "names": ["血钠", "血清钠", "钠", "钠离子", "Na", "Na+"],
        "std": "mmol/L",
        "unit": {"": 1.0, "mmol/l": 1.0, "meq/l": 1.0, "mg/dl": 1 / 2.3},
        "critical": lambda v: v < 120.0 or v > 160.0,
    },
    "血糖": {
        "names": ["血糖", "葡萄糖", "GLU", "BG"],
        "std": "mmol/L",
        "unit": {"": 1.0, "mmol/l": 1.0, "mg/dl": 1 / 18.018, "g/l": 1 / 0.18016},
        "critical": lambda v: v < 2.8 or v > 22.2,
    },
    "血钙": {
        "names": ["血钙", "血清钙", "钙", "Ca", "Ca2+", "总钙", "血清总钙"],
        "std": "mmol/L",
        "unit": {"": 1.0, "mmol/l": 1.0, "mg/dl": 1 / 4.008, "meq/l": 1 / 2.0},
        "critical": lambda v: v < 1.5 or v > 3.5,
    },
    "血红蛋白": {
        "names": ["血红蛋白", "HGB", "HB"],
        "std": "g/L",
        "unit": {"": 1.0, "g/l": 1.0, "g/dl": 10.0, "mg/dl": 1 / 100.0},
        "critical": lambda v: v < 60.0,
    },
    "血小板": {
        "names": ["血小板", "PLT"],
        "std": "10^9/L",
        "unit": {"": 1.0, "x10^9/l": 1.0, "10^9/l": 1.0, "10^3/ul": 1.0, "x10^3/ul": 1.0, "/ul": 1 / 1000.0},
        "critical": lambda v: v < 30.0,
    },
    "肌酐": {
        "names": ["肌酐", "血清肌酐", "CREA", "CR", "SCR"],
        "std": "umol/L",
        "unit": {"": 1.0, "umol/l": 1.0, "mg/dl": 88.4, "mmol/l": 1000.0},
        "critical": lambda v: v > 707.0,
    },
    "乳酸": {
        "names": ["乳酸", "LAC", "lactate"],
        "std": "mmol/L",
        "unit": {"": 1.0, "mmol/l": 1.0, "mg/dl": 1 / 9.0},
        "critical": lambda v: v > 4.0,
    },
    "白细胞": {
        "names": ["白细胞", "WBC"],
        "std": "10^9/L",
        "unit": {"": 1.0, "x10^9/l": 1.0, "10^9/l": 1.0, "10^3/ul": 1.0, "x10^3/ul": 1.0, "/ul": 1 / 1000.0},
        "critical": lambda v: v < 2.0 or v > 30.0,
    },
    "APTT": {
        "names": ["APTT", "活化部分凝血活酶时间"],
        "std": "s",
        "unit": {"": 1.0, "s": 1.0, "秒": 1.0},
        "critical": lambda v: v > 150.0,
    },
    "纤维蛋白原": {
        "names": ["纤维蛋白原", "FIB"],
        "std": "g/L",
        "unit": {"": 1.0, "g/l": 1.0, "mg/dl": 1 / 100.0},
        "critical": lambda v: v < 0.8,
    },
    "D-二聚体": {
        "names": ["D-二聚体", "D二聚体", "DDIMER", "D-DIMER"],
        "std": "mg/L FEU",
        "unit": {"": 1.0, "mg/l": 1.0, "mg/lfeu": 1.0, "ug/ml": 1.0, "ng/ml": 1 / 1000.0, "ug/l": 1 / 1000.0},
        "critical": lambda v: v > 10.0,
    },
    "淀粉酶": {
        "names": ["淀粉酶", "血清淀粉酶", "AMY"],
        "std": "U/L",
        "unit": {"": 1.0, "u/l": 1.0, "iu/l": 1.0},
        "critical": lambda v: v > 1000.0,
    },
    "肌酸激酶": {
        "names": ["肌酸激酶", "CK", "CPK"],
        "std": "U/L",
        "unit": {"": 1.0, "u/l": 1.0, "iu/l": 1.0},
        "critical": lambda v: v > 1000.0,
    },
    "总胆红素": {
        "names": ["总胆红素", "血清总胆红素", "TBIL", "BIL"],
        "std": "umol/L",
        "unit": {"": 1.0, "umol/l": 1.0, "mg/dl": 17.1},
        "critical": lambda v: v > 342.0,
    },
    "血氨": {
        "names": ["血氨", "血清氨", "氨", "NH3"],
        "std": "umol/L",
        "unit": {"": 1.0, "umol/l": 1.0, "ug/dl": 0.587},
        "critical": lambda v: v > 100.0,
    },
    "pH": {
        "names": ["pH", "酸碱度"],
        "std": "",
        "unit": {"": 1.0, "ph": 1.0, "酸碱度": 1.0},
        "critical": lambda v: v < 7.20 or v > 7.60,
    },
    "PaCO2": {
        "names": ["PaCO2", "PCO2", "二氧化碳分压"],
        "std": "mmHg",
        "unit": {"": 1.0, "mmhg": 1.0, "kpa": 7.50062},
        "critical": lambda v: v < 20.0 or v > 70.0,
    },
    "PaO2": {
        "names": ["PaO2", "PO2", "氧分压"],
        "std": "mmHg",
        "unit": {"": 1.0, "mmhg": 1.0, "kpa": 7.50062},
        "critical": lambda v: v < 40.0,
    },
}

UNITS = {
    "血钾": ["mmol/L", "mg/dL", "mEq/L"],
    "血钠": ["mmol/L", "mg/dL"],
    "血糖": ["mmol/L", "mg/dL", "g/L"],
    "血钙": ["mmol/L", "mg/dL", "mEq/L"],
    "血红蛋白": ["g/L", "g/dL", "mg/dL"],
    "血小板": ["×10^9/L", "/uL"],
    "肌酐": ["μmol/L", "mg/dL", "mmol/L"],
    "乳酸": ["mmol/L", "mg/dL"],
    "白细胞": ["×10^9/L", "/uL"],
    "APTT": ["s", "秒"],
    "纤维蛋白原": ["g/L", "mg/dL"],
    "D-二聚体": ["mg/L FEU", "ng/mL"],
    "淀粉酶": ["U/L"],
    "肌酸激酶": ["U/L"],
    "总胆红素": ["μmol/L", "mg/dL"],
    "血氨": ["μmol/L", "μg/dL"],
    "pH": [""],
    "PaCO2": ["mmHg", "kPa"],
    "PaO2": ["mmHg", "kPa"],
}


def ref_judge(value_text, range_text):
    """返回 'low'/'normal'/'high'/None（参考实现，只处理普通区间与 < <= > >= 与 ~ —）。"""
    try:
        v = float(value_text)
    except ValueError:
        return None
    r = range_text.replace("～", "-").replace("~", "-").replace("—", "-").replace("–", "-").strip()
    if not r:
        return None
    if r.startswith("<="):
        return "high" if v > float(r[2:]) else "normal"
    if r.startswith("<"):
        return "high" if v >= float(r[1:]) else "normal"
    if r.startswith(">="):
        return "low" if v < float(r[2:]) else "normal"
    if r.startswith(">"):
        return "low" if v <= float(r[1:]) else "normal"
    parts = r.replace(" ", "").split("-")
    # 与 MoonBit 一致：2 段普通区间；3 段下限为负；4 段上下限都为负
    try:
        if len(parts) == 2:
            if parts[0] == "" or parts[1] == "":
                return None
            lo, hi = float(parts[0]), float(parts[1])
        elif len(parts) == 3:
            if parts[0] != "" or parts[2] == "":
                return None
            lo, hi = float("-" + parts[1]), float(parts[2])
        elif len(parts) == 4 and parts[0] == "" and parts[2] == "":
            lo, hi = float("-" + parts[1]), float("-" + parts[3])
        else:
            return None
    except ValueError:
        return None
    if lo > hi:
        return None
    if v < lo:
        return "low"
    if v > hi:
        return "high"
    return "normal"


def ref_critical(name, value_text, unit):
    """返回博中规则名 or None（未命中/单位不识别）。"""
    key = name.strip().lower().replace(" ", "")
    for rule_name, spec in RULES.items():
        if key not in [n.lower() for n in spec["names"]]:
            continue
        try:
            v = float(value_text)
        except ValueError:
            return None
        u = unit.strip().lower().replace(" ", "")
        # 归一化与 MoonBit 一致：μ→u、×→x、⁹→^9、³→^3、²→^2、全角／→/
        u = (u.replace("μ", "u").replace("µ", "u")
              .replace("×", "x").replace("⁹", "^9").replace("³", "^3").replace("²", "^2")
              .replace("／", "/"))
        if u not in spec["unit"]:
            return None  # 单位不识别 -> verify，不算命中
        conv = v * spec["unit"][u]
        return rule_name if spec["critical"](conv) else None
    return None


# ---------- 随机生成 ----------
def gen_value(lo, hi, decimals=2):
    x = random.uniform(lo, hi)
    return round(x, decimals)


def make_cases(n):
    cases = []
    rule_names = list(UNITS.keys())
    for _ in range(n):
        nm = random.choice(rule_names)
        spec = RULES[nm]
        unit = random.choice(UNITS[nm])
        # 数值范围：覆盖边界附近（取规则阈值附近随机）
        if nm == "pH":
            v = round(random.uniform(6.9, 7.8), 2)
        elif nm in ("PaO2", "PaCO2"):
            v = round(random.uniform(10, 120), 1)
        elif nm == "血小板":
            v = round(random.uniform(5, 800), 0)
        elif nm == "白细胞":
            v = round(random.uniform(0.5, 60), 1)
        elif nm in ("肌酐",):
            v = round(random.uniform(20, 1200), 0)
        elif nm in ("血钾", "血钠", "血糖", "血钙", "乳酸", "血氨", "总胆红素", "纤维蛋白原", "D-二聚体", "APTT"):
            v = round(random.uniform(0.2, 30), 2)
        else:
            v = round(random.uniform(0.5, 4000), 1)
        # 参考范围：随机选一种写法
        style = random.choice(["plain", "atmost", "atleast", "tilde", "neg"])
        if style == "atmost":
            rng = "<" + str(round(random.uniform(1, 50), 2))
        elif style == "atleast":
            rng = ">=" + str(round(random.uniform(0.1, 10), 1))
        elif style == "tilde":
            a, b = sorted([round(random.uniform(0.5, 20), 1), round(random.uniform(20, 100), 1)])
            rng = f"{a}~{b}"
        elif style == "neg":
            rng = f"-{round(random.uniform(1,5),1)}-{round(random.uniform(0.1,2),1)}"
        else:
            a, b = sorted([round(random.uniform(1, 50), 1), round(random.uniform(50, 200), 1)])
            rng = f"{a}-{b}"
        cases.append({"name": nm, "value": str(v), "unit": unit, "range": rng})
    return cases


def run_cli(cases):
    text = "\n".join(f"{c['name']} | {c['value']} | {c['unit']} | {c['range']}" for c in cases) + "\n"
    fd, path = tempfile.mkstemp(suffix=".txt", text=True)
    os.close(fd)
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)
    try:
        out = subprocess.run(
            ["moon", "run", "cmd/main", "--", "check", path, "--json"],
            capture_output=True, text=True, encoding="utf-8",
        )
        if out.returncode not in (0, 2):
            print("CLI 失败:", out.stderr[:500])
            sys.exit(2)
        return json.loads(out.stdout)
    finally:
        os.unlink(path)


def main():
    n = int(sys.argv[1]) if len(sys.argv) > 1 else 300
    cases = make_cases(n)
    res = run_cli(cases)
    items = res["items"]
    criticals = res["criticals"]
    assert len(items) == len(cases), (len(items), len(cases))

    level_diff = 0
    crit_diff = 0
    crit_hit_by_cli = {}
    for c in criticals:
        crit_hit_by_cli.setdefault(c["name"], []).append(c)

    for i, (case, it) in enumerate(zip(cases, items)):
        ref_level = ref_judge(case["value"], case["range"])
        cli_level = it["level"] if it["level"] else None
        if ref_level != cli_level:
            level_diff += 1
            if level_diff <= 10:
                print(f"[level差] {case}  ref={ref_level} cli={cli_level}")
        # 危急值：参考实现 vs CLI（CLI 的 criticals 里按 name/value/unit 找）
        ref_c = ref_critical(case["name"], case["value"], case["unit"])
        cli_hit = any(
            x["name"] == case["name"] and x["value"] == case["value"] and x["unit"] == case["unit"]
            for x in crit_hit_by_cli.get(case["name"], [])
        )
        # 注意：CLI 的 critical 命中按「规则」报出，name 是原始录入名；不一一对应时会重复
        if (ref_c is not None) != cli_hit:
            crit_diff += 1
            if crit_diff <= 10:
                print(f"[危急值差] {case}  ref={ref_c} cli_hit={cli_hit}")
    print(f"总用例 {n}；level 差异 {level_diff}；危急值差异 {crit_diff}")
    return 0 if level_diff == 0 and crit_diff == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
