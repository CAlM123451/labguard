#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""端到端对拍：同一份输入，比较
  ① MoonBit CLI (`moon run cmd/main -- check <file> --json`)
  ② 浏览器端真正发布的 JS 模块 (`demo/site/labguard_demo.js`，经 scripts/run_demo_bridge.mjs 调用)

这不是「Python 重写 vs MoonBit」的规则对拍（那是 cross_check.py），
而是「同一份实现、两个后端（native ↔ js）」的输出一致性——保证在线 demo 与命令行给出同一个结论。

用法：python scripts/cross_check_js.py [N]     # 默认 N=200
退出码：0 全一致；1 有差异。
"""
import json
import os
import random
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)

random.seed(20261228)
NAMES = ["血钾", "血清钾", "血钠", "血糖", "肌酐", "ALT", "AST", "总胆红素",
         "肌钙蛋白I", "白蛋白", "尿酸", "C反应蛋白"]
UNITS = ["mmol/L", "mg/dL", "μmol/L", "U/L", "ng/mL", "g/dL", ""]
RNGS = ["3.5-5.3", "<0.04", "≤21", "70-99", "137-147", "", "3.5~5.3", "-1-5"]
VALS = ["5.9", "6.8", "2.5", "0", "-1", "999999", "1e9", "待复查", "", "0.0001"]

N = int(sys.argv[1]) if len(sys.argv) > 1 else 200
lines = []
for _ in range(N):
    for _ in range(random.randint(1, 4)):
        lines.append(" | ".join([random.choice(NAMES), random.choice(VALS),
                                 random.choice(UNITS), random.choice(RNGS)]))
txt = "\n".join(lines)

tmp = tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False, encoding="utf-8")
tmp.write(txt)
tmp.close()
path = tmp.name
jsout = path + ".json"

cli = subprocess.run(["moon", "run", "cmd/main", "--", "check", path, "--json"],
                     capture_output=True, text=True, encoding="utf-8")
if not cli.stdout.strip():
    print("CLI 无输出:", cli.stderr[:400])
    sys.exit(2)
j = json.loads(cli.stdout)          # 注意：rc=2 表示「发现危急值」，不是失败
# CLI 的「无法判定」是 level:null，JS 端是 "unknown" —— 归一到同一语义再比
def norm(level):
    return "unknown" if level in (None, "", "unknown") else level

cli_items = [(it["name"], it["value"], norm(it.get("level")), it.get("arrow", "")) for it in j["items"]]

node = subprocess.run(["node", "scripts/run_demo_bridge.mjs", path, jsout],
                      capture_output=True, text=True, encoding="utf-8")
if node.returncode != 0:
    print("JS 桥接失败:", node.stderr[:400])
    sys.exit(2)
js_items = []
for row in json.load(open(jsout, encoding="utf-8")):
    for it in row["items"]:
        js_items.append((it["name"], it["value"], norm(it.get("level")), it.get("arrow", "")))

same = cli_items == js_items
first_diff = None
if not same:
    for i, (a, b) in enumerate(zip(cli_items, js_items)):
        if a != b:
            first_diff = {"i": i, "cli": a, "js": b}
            break
    if first_diff is None:
        first_diff = {"i": min(len(cli_items), len(js_items)),
                      "cli_len": len(cli_items), "js_len": len(js_items)}

print(json.dumps({"n_lines": N, "cli_items": len(cli_items), "js_items": len(js_items),
                  "identical": same, "first_diff": first_diff}, ensure_ascii=False, indent=1))
os.unlink(path)
if os.path.exists(jsout):
    os.unlink(jsout)
sys.exit(0 if same else 1)
