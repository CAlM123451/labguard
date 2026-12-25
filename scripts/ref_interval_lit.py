#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""B. 「参考区间建立 / 验证」的原始文献（NCBI E-utilities，key 从 ~/.labguard_ncbi_key 读）。

检索主题：CLSI C28-A3、WS/T 402、参考区间建立方法（非参数/参数/间接法）、中国人群参考区间研究、
妊娠/儿童/老年人群参考区间等。输出 docs/ref_interval_lit.json + docs/REF_INTERVAL_LIT.md。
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

TOPICS = {
    "参考区间建立（C28-A3 / 总体）": "reference intervals establishing verifying clinical laboratory C28-A3",
    "参考区间间接法（大数据）": "reference intervals indirect method big data laboratory",
    "中国成人生化参考区间": "reference intervals Chinese adult population clinical chemistry",
    "儿童参考区间": "pediatric reference intervals CALIPER",
    "老年参考区间": "reference intervals elderly population laboratory",
    "妊娠期参考区间": "reference intervals pregnancy laboratory",
    "参考区间验证（WS/T 402 方法）": "verification of reference intervals 20 subjects laboratory",
    "生物学变异与参考区间": "biological variation reference intervals EFLM",
    "检验项目参考值标准化": "harmonization reference values laboratory medicine",
    "eGFR 参考区间/决策值": "eGFR reference interval decision limit CKD-EPI",
}


def esearch(term, retmax=3):
    q = {"db": "pubmed", "term": term, "retmode": "json", "retmax": str(retmax), "sort": "relevance"}
    if KEY:
        q["api_key"] = KEY
    u = BASE + "esearch.fcgi?" + urllib.parse.urlencode(q)
    with urllib.request.urlopen(urllib.request.Request(u, headers=UA), timeout=30) as r:
        return json.loads(r.read().decode("utf-8")).get("esearchresult", {}).get("idlist", [])


def esummary(ids):
    q = {"db": "pubmed", "id": ",".join(ids), "retmode": "json"}
    if KEY:
        q["api_key"] = KEY
    u = BASE + "esummary.fcgi?" + urllib.parse.urlencode(q)
    with urllib.request.urlopen(urllib.request.Request(u, headers=UA), timeout=30) as r:
        return json.loads(r.read().decode("utf-8")).get("result", {})


def main():
    out = {}
    for name, term in TOPICS.items():
        ids = esearch(term, 3)
        time.sleep(0.35 if KEY else 0.6)
        res = esummary(ids)
        rows = []
        for pid in ids:
            r = res.get(pid, {})
            rows.append({"pmid": pid, "title": r.get("title", ""),
                         "journal": r.get("fulljournalname", ""), "pubdate": r.get("pubdate", ""),
                         "authors": [a["name"] for a in r.get("authors", [])][:2]})
        out[name] = {"query": term, "top": rows}
        t = rows[0] if rows else None
        print(f"{name:<24} {t['pmid'] if t else '-':>9} {(t['pubdate'][:4] if t else '')}  {t['title'][:70] if t else ''}")
    json.dump(out, open("docs/ref_interval_lit.json", "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    print("\nwritten docs/ref_interval_lit.json")


if __name__ == "__main__":
    main()
