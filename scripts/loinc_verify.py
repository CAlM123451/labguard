#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""用 LOINC 公开检索 API（clinicaltables.nlm.nih.gov）校验 34 个 LOINC 码的官方全名。

无需登录/密钥（NLM 提供的公开 LOINC 临床表检索）。
输出：docs/LOINC_VERIFY.md + docs/loinc_verify.json
用法：python scripts/loinc_verify.py
"""
import json
import time
import urllib.parse
import urllib.request

BASE = "https://clinicaltables.nlm.nih.gov/api/loinc_items/v3/search"
UA = {"User-Agent": "labguard research (LOINC clinical tables)"}

CODES = {
 "potassium": "2823-3", "sodium": "2951-2", "chloride": "2075-0", "urea": "3094-0",
 "creatinine": "2160-0", "calcium": "17861-6", "phosphate": "2777-1", "magnesium": "2601-3",
 "ck": "2157-6", "ldh": "14804-9", "crp": "1988-5",
 "alt": "1742-6", "ast": "1920-8", "alp": "6768-6", "ggt": "2324-2",
 "total_protein": "2885-2", "albumin": "1751-7", "total_bilirubin": "1975-2", "amylase": "1798-8",
 "iron": "2498-4", "prealbumin": "14338-8", "transferrin": "3034-6", "beta2_microglobulin": "83078-6",
 "ph": "2744-1", "paco2": "2019-8", "pao2": "2703-7", "hco3": "1963-8", "be": "19235-1",
 "glucose": "2345-7", "hba1c": "4548-4",
 "inr": "6301-6", "aptt": "3173-2", "pt": "5902-2", "fibrinogen": "3255-7",
}


def lookup(code):
    q = urllib.parse.urlencode({"terms": code, "maxList": 1, "df": "LOINC_NUM,LONG_COMMON_NAME"})
    with urllib.request.urlopen(urllib.request.Request(BASE + "?" + q, headers=UA), timeout=30) as r:
        d = json.loads(r.read().decode("utf-8"))
    rows = d[3] if len(d) > 3 and d[3] else []
    if rows and rows[0][0] == code:
        return rows[0][1]
    return None


def main():
    out = {}
    ok = 0
    for rid, code in CODES.items():
        try:
            name = lookup(code)
        except Exception as e:
            name = None
            print(f"{rid:<16} {code:<10} ERR {e}")
        found = name is not None
        ok += 1 if found else 0
        out[rid] = {"code": code, "long_common_name": name, "found": found}
        print(f"{rid:<16} {code:<10} {'OK ' if found else 'MISS'} {name or ''}")
        time.sleep(0.12)
    json.dump(out, open("docs/loinc_verify.json", "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    lines = ["# LOINC 码校验（官方全名）\n",
             "> 来源：LOINC 公开检索 API（clinicaltables.nlm.nih.gov/api/loinc_items，无需登录）；`scripts/loinc_verify.py`",
             f"> 结果：**{ok}/{len(CODES)}** 个码在 LOINC 中查到官方全名。\n",
             "| 分析物 | LOINC 码 | 官方全名 |", "|---|---|---|"]
    for rid, v in out.items():
        lines.append(f"| {rid} | `{v['code']}` | {v['long_common_name'] or '（未找到）'} |")
    lines += ["", "## 说明",
              "- 校验只确认「码是 LOINC 里的合法码、官方全名是什么」；**不改变**本库的阈值/区间数值；",
              "- 若官方全名与我们的 label 不完全一致（如 LDL 为 LDH 的乳酸→丙酮酸反应法 14804-9），以官方全名为准；",
              "- 更多信息：https://loinc.org/<code>"]
    open("docs/LOINC_VERIFY.md", "w", encoding="utf-8").write("\n".join(lines) + "\n")
    print(f"\nverified {ok}/{len(CODES)}; written docs/LOINC_VERIFY.md + docs/loinc_verify.json")


if __name__ == "__main__":
    main()
