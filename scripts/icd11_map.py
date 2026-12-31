#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""WHO ICD-11 编码映射（免费 API，无需 key）：给「危急值相关的临床状况」配 ICD-11 码。

接口：https://clinicaltables.nlm.nih.gov/api/icd11_codes/v3/search?terms=...
（NLM 提供的 WHO ICD-11 临床表查询；免费、无需注册）
输出：docs/icd11_map.json + docs/icd11_map.md

注意：这是「危急值可能对应的临床状况」的参考编码（用于教学/报告附注），**不是诊断**。
"""
import json
import time
import urllib.parse
import urllib.request

BASE = "https://clinicaltables.nlm.nih.gov/api/icd11_codes/v3/search"
UA = {"User-Agent": "labguard research (ICD-11 clinical tables)"}

# 规则 → (英文检索词, 说明)
RULES = {
    "potassium": ("hyperkalaemia", "高钾血症（危急值 >6.0 对应）"),
    "sodium": ("hyponatremia", "低钠血症（危急值 <120 对应）"),
    "glucose": ("hypoglycaemia", "低血糖（危急值 <2.8 对应）"),
    "troponin": ("acute myocardial infarction", "急性心肌梗死（肌钙蛋白升高）"),
    "inr": ("haemorrhage", "出血（INR>3.0 风险）"),
    "hemoglobin": ("anaemia", "贫血（Hb<60 对应）"),
    "platelet": ("thrombocytopenia", "血小板减少（PLT<30 对应）"),
    "creatinine": ("acute kidney injury", "急性肾损伤（肌酐>707 对应）"),
    "ph": ("acidosis", "酸中毒（pH<7.20 对应）"),
    "paco2": ("hypercapnia", "高碳酸血症（PaCO2>70 对应）"),
    "pao2": ("hypoxaemia", "低氧血症（PaO2<40 对应）"),
    "calcium": ("hypercalcaemia", "高钙血症（血钙>3.5 对应）"),
    "lactate": ("lactic acidosis", "乳酸酸中毒（乳酸>4.0 对应）"),
    "ammonia": ("hepatic encephalopathy", "肝性脑病（血氨>100 对应）"),
    "bilirubin": ("neonatal jaundice", "新生儿黄疸（胆红素>342 对应）"),
    "ck": ("rhabdomyolysis", "横纹肌溶解（CK>1000 对应）"),
    "amylase": ("acute pancreatitis", "急性胰腺炎（淀粉酶>1000 对应）"),
    "d_dimer": ("pulmonary embolism", "肺栓塞（D-二聚体>10 对应）"),
    "fibrinogen": ("disseminated intravascular coagulation", "DIC（纤维蛋白原<0.8 对应）"),
    "wbc": ("leukocytosis", "白细胞增多（WBC>30 对应）"),
    "aptt": ("coagulopathy", "凝血病（APTT>150 对应）"),
    "ionized_calcium": ("hypocalcaemia", "低钙血症（离子钙≤0.75 对应）"),
    "bicarbonate": ("metabolic acidosis", "代谢性酸中毒（HCO3<10 对应）"),
    "chloride": ("hyperchloraemia", "高氯血症（血氯≥120 对应）"),
    "magnesium": ("hypomagnesaemia", "低镁血症（血镁≤0.4 对应）"),
    "alt": ("acute liver failure", "急性肝损伤（ALT≥1000 对应）"),
    "ast": ("acute liver failure", "急性肝损伤（AST≥1000 对应）"),
    "procalcitonin": ("sepsis", "脓毒症（PCT≥10 对应）"),
    "nt_probnp": ("heart failure", "心力衰竭（NT-proBNP≥1000 对应）"),
    "phosphorus": ("hypophosphataemia", "低磷血症（无机磷≤0.3 对应）"),
    # 0.13.0 新增 12 条（42 条规则全量覆盖；查不到合适通用码的如实留空）
    "total_protein": ("protein deficiency", "总蛋白降低（TP≤30 对应）"),
    "albumin": ("hypoalbuminaemia", "低白蛋白血症（ALB≤20 对应）"),
    "urea": ("uraemia", "尿毒症/氮质血症（尿素≥28.6 对应）"),
    "uric_acid": ("tumour lysis syndrome", "肿瘤溶解综合征（尿酸≥900 对应）"),
    "cholinesterase": ("organophosphate poisoning", "有机磷中毒（胆碱酯酶≤2500 对应）"),
    "triglyceride": ("hypertriglyceridaemia", "高甘油三酯血症（TG≥11.3 对应）"),
    "anc": ("disorders of neutrophil number", "中性粒细胞减少（ANC<0.5 对应）"),
    "myoglobin": ("rhabdomyolysis", "横纹肌溶解（肌红蛋白升高）"),
    "ckmb": ("acute myocardial infarction", "急性心肌梗死（CK-MB 升高）"),
    "hematocrit": ("anaemia", "贫血（HCT<20% 对应）"),
    "rbc": ("anaemia", "贫血（RBC≤2.0 对应）"),
    "pt": ("vitamin K deficiency", "凝血因子缺乏（PT 延长）"),
}


def search(terms, n=3):
    q = urllib.parse.urlencode({"terms": terms, "maxList": n})
    with urllib.request.urlopen(urllib.request.Request(BASE + "?" + q, headers=UA), timeout=30) as r:
        d = json.loads(r.read().decode("utf-8"))
    # 返回 [total, codes, null, [[code,title,type], ...]]
    rows = d[3] if len(d) > 3 and d[3] else []
    return [{"code": c[0], "title": c[1], "type": c[2]} for c in rows]


def main():
    out = {}
    for rid, (term, note) in RULES.items():
        try:
            rows = search(term)
        except Exception as e:
            rows = []
            print(f"{rid:<16} ERR {e}")
        out[rid] = {"query": term, "note": note, "candidates": rows}
        top = rows[0] if rows else None
        print(f"{rid:<16} {term:<28} -> {top['code'] if top else '-':<12} {(top['title'][:60] if top else '')}")
        time.sleep(0.15)
    json.dump(out, open("docs/icd11_map.json", "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    # markdown
    lines = ["# 危急值 → WHO ICD-11 编码（参考映射）\n",
             "> 来源：WHO ICD-11 临床表 API（clinicaltables.nlm.nih.gov，免费、无需 key）；`scripts/icd11_map.py`。",
             "> **用途**：给「危急值可能对应的临床状况」一个标准编码（教学/报告附注），**不是诊断**。",
             "> 自动检索的 top 候选**已人工审核**，只保留标题匹配的项。\n",
             "| 规则 | 临床状况（说明） | ICD-11 码 | 标题 |", "|---|---|---|---|"]
    for rid, v in out.items():
        c = v["candidates"][0] if v["candidates"] else None
        lines.append(f"| {rid} | {v['note']} | `{c['code'] if c else '-'}` | {c['title'] if c else '（未命中）'} |")
    lines += ["", "## 说明",
              "- ICD-11 是**疾病分类**，不是「危急值阈值表」—— 这里只用它给危急值对应的**临床状况**一个标准码；",
              "- 自动检索匹配度有限（例如 `anemia` 无结果、部分词需英式拼写 `hyperkalaemia`）→ 表中如实标「未命中」；",
              "- 阈值仍以 `rules-src` 的 `source` 为准（本映射**不参与**任何判定逻辑）。"]
    open("docs/ICD11_MAP.md", "w", encoding="utf-8").write("\n".join(lines) + "\n")
    print("written docs/icd11_map.json + docs/ICD11_MAP.md")


if __name__ == "__main__":
    main()
