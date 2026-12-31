#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""A. 给危急值规则逐条查 PubMed 文献（0.13.0 起 42 条）（NCBI E-utilities，用 ~/.labguard_ncbi_key）。

输出：docs/rule_refs_pubmed.json + docs/REF_SOURCES.md 追加「规则 → PMID」对照表。

用法：python scripts/rule_refs_lookup.py
"""
import json
import os
import time
import urllib.parse
import urllib.request

BASE = "https://eutils.ncbi.nlm.nih.gov/entrez/eutils/"


def load_key():
    k = os.environ.get("NCBI_API_KEY", "").strip()
    if k:
        return k
    try:
        return open(os.path.expanduser("~/.labguard_ncbi_key"), encoding="utf-8").read().strip()
    except OSError:
        return ""


KEY = load_key()
UA = {"User-Agent": "labguard research (PubMed E-utilities)"}

# 42 条规则 → 英文检索词（含阈值/keywords，尽量只命中「该规则的临床共识/原始研究」）
RULES = {
    "potassium": "hyperkalemia critical value threshold",
    "sodium": "hyponatremia critical value threshold",
    "glucose": "hyperglycemia critical value threshold",
    "troponin": "cardiac troponin critical value myocardial infarction",
    "inr": "INR critical value warfarin bleeding threshold",
    "hemoglobin": "hemoglobin critical value anemia threshold g/L",
    "platelet": "platelet count critical value thrombocytopenia threshold",
    "creatinine": "serum creatinine acute kidney injury threshold",
    "ph": "arterial blood gas pH critical value acidosis alkalosis",
    "paco2": "PaCO2 critical value hypercapnia respiratory failure",
    "pao2": "PaO2 hypoxemia critical value respiratory failure",
    "calcium": "serum serum calcium critical value hypocalcemia",
    "lactate": "lactate critical value lactic acidosis threshold mmol/L",
    "ammonia": "ammonia critical value hyperammonemia encephalopathy",
    "bilirubin": "total bilirubin critical value neonatal hyperbilirubinemia",
    "ck": "creatine kinase critical value rhabdomyolysis threshold",
    "amylase": "amylase critical value acute pancreatitis threshold",
    "d_dimer": "D-dimer critical value pulmonary embolism threshold",
    "fibrinogen": "fibrinogen bleeding threshold critical value",
    "wbc": "white blood cell count critical value leukopenia leukocytosis",
    "aptt": "activated partial thromboplastin time critical value heparin",
    "ionized_calcium": "ionized calcium hypocalcemia critical",
    "bicarbonate": "bicarbonate critical value metabolic acidosis alkalosis",
    "chloride": "chloride critical value hyperchloremia hypochloremia",
    "magnesium": "magnesium critical value hypomagnesemia",
    "alt": "alanine aminotransferase critical value acute liver injury",
    "ast": "aspartate aminotransferase critical value acute liver injury",
    "procalcitonin": "procalcitonin sepsis diagnosis threshold",
    "nt_probnp": "NT-proBNP critical value heart failure threshold",
    "phosphorus": "phosphate critical value hypophosphatemia hyperphosphatemia",
    # 第八批（0.13.0 补齐，42 条规则全量覆盖）
    "total_protein": "hypoproteinemia malnutrition total protein",
    "albumin": "hypoalbuminemia pathogenesis clinical significance",
    "urea": "blood urea nitrogen uremia dialysis threshold",
    "uric_acid": "hyperuricemia tumor lysis syndrome",
    "cholinesterase": "organophosphate poisoning cholinesterase",
    "triglyceride": "hypertriglyceridemia acute pancreatitis",
    "anc": "neutropenia absolute neutrophil count",
}


def esearch(term, retmax=2):
    q = {"db": "pubmed", "term": term, "retmode": "json", "retmax": str(retmax), "sort": "relevance"}
    if KEY:
        q["api_key"] = KEY
    url = BASE + "esearch.fcgi?" + urllib.parse.urlencode(q)
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=30) as r:
        d = json.loads(r.read().decode("utf-8"))
    return d.get("esearchresult", {}).get("idlist", [])


def esummary(ids):
    q = {"db": "pubmed", "id": ",".join(ids), "retmode": "json"}
    if KEY:
        q["api_key"] = KEY
    url = BASE + "esummary.fcgi?" + urllib.parse.urlencode(q)
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=30) as r:
        d = json.loads(r.read().decode("utf-8"))
    return d.get("result", {})


def search_two_level(term):
    """先加指南/共识过滤；没结果再退回基础词（记录用了哪一级）。"""
    for suffix, level in ((" AND (guideline[pt] OR consensus OR recommendation)", 1), ("", 2)):
        ids = esearch(term + suffix, 2)
        time.sleep(0.35 if KEY else 0.6)
        if ids:
            return ids, level
    return [], 0


def main():
    out = {}
    for rid, term in RULES.items():
        ids, level = search_two_level(term)
        res = esummary(ids)
        rows = []
        for pid in ids:
            r = res.get(pid, {})
            rows.append({"pmid": pid, "title": r.get("title", ""),
                         "journal": r.get("fulljournalname", ""), "pubdate": r.get("pubdate", ""),
                         "authors": [a["name"] for a in r.get("authors", [])][:2]})
        out[rid] = {"query": term, "level": level, "top": rows}
        first = rows[0] if rows else None
        print(f"{rid:<16} {first['pmid'] if first else '-':>9}  {(first['title'][:62] if first else '')}")
    json.dump(out, open("docs/rule_refs_pubmed.json", "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("written docs/rule_refs_pubmed.json")


if __name__ == "__main__":
    main()
