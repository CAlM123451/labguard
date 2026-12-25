#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""PubMed 文献查询（NCBI E-utilities）：给危急值规则/参考区间找「出处文献」。

无需 API key 即可用（限 3 req/s）；有 key 更快（10 req/s）：
  export NCBI_API_KEY=xxxxx       # 可选（NCBI 账号 → Account settings → API Key Management）

用法：
  python scripts/pubmed_lookup.py                 # 对内置规则主题查 1 条 top 文献
  python scripts/pubmed_lookup.py --query "reference change value biological variation"
  python scripts/pubmed_lookup.py --json          # 输出 JSON（写进 docs/pubmed_sources.json）
说明：只做检索（esearch）+ 摘要（esummary），不下载全文；结果用于 docs/REF_SOURCES.md 的人工复核。
"""
import json
import os
import sys
import time
import urllib.parse
import urllib.request

BASE = "https://eutils.ncbi.nlm.nih.gov/entrez/eutils/"
def _load_key():
    """优先级：环境变量 NCBI_API_KEY > ~/.labguard_ncbi_key（仓库外，不入 git）"""
    k = os.environ.get("NCBI_API_KEY", "").strip()
    if k:
        return k
    try:
        with open(os.path.expanduser("~/.labguard_ncbi_key"), encoding="utf-8") as f:
            return f.read().strip()
    except OSError:
        return ""


API_KEY = _load_key()
UA = {"User-Agent": "labguard research (mailto:labguard@example.invalid)"}

# 与危急值/参考区间直接相关的主题（中文名 → 英文检索词）
TOPICS = {
    "RCV 参考变化值": "reference change value biological variation Harris Yasaka",
    "危急值临界值": "critical values laboratory medicine consensus",
    "WS/T 404 参考区间": "reference intervals Chinese adult population biochemistry",
    "eGFR CKD-EPI 2021": "CKD-EPI 2021 creatinine equation GFR",
    "校正钙 Payne": "corrected calcium albumin Payne formula",
    "阴离子间隙": "anion gap clinical interpretation",
    "渗透压": "serum osmolality calculated osmolarity",
    "A-a 梯度": "alveolar arterial oxygen gradient",
    "SBE 碱剩余": "standard base excess Siggaard-Andersen",
    "PI 参考区间": "reference interval verification CLSI C28-A3",
}


def esearch(term, retmax=3):
    q = {"db": "pubmed", "term": term, "retmode": "json", "retmax": str(retmax),
         "sort": "relevance"}
    if API_KEY:
        q["api_key"] = API_KEY
    url = BASE + "esearch.fcgi?" + urllib.parse.urlencode(q)
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=30) as r:
        d = json.loads(r.read().decode("utf-8"))
    return d.get("esearchresult", {}).get("idlist", [])


def esummary(ids):
    if not ids:
        return {}
    q = {"db": "pubmed", "id": ",".join(ids), "retmode": "json"}
    if API_KEY:
        q["api_key"] = API_KEY
    url = BASE + "esummary.fcgi?" + urllib.parse.urlencode(q)
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=30) as r:
        d = json.loads(r.read().decode("utf-8"))
    return d.get("result", {})


def main():
    if "--query" in sys.argv:
        term = sys.argv[sys.argv.index("--query") + 1]
        ids = esearch(term, 5)
        time.sleep(0.4)
        res = esummary(ids)
        out = []
        for pid in ids:
            r = res.get(pid, {})
            out.append({"pmid": pid, "title": r.get("title", ""), "journal": r.get("fulljournalname", ""),
                        "pubdate": r.get("pubdate", ""), "authors": [a["name"] for a in r.get("authors", [])][:3]})
        print(json.dumps(out, ensure_ascii=False, indent=2))
        return 0
    all_out = {}
    for name, term in TOPICS.items():
        ids = esearch(term, 2)
        time.sleep(0.4)
        res = esummary(ids)
        rows = []
        for pid in ids:
            r = res.get(pid, {})
            rows.append({"pmid": pid, "title": r.get("title", ""), "journal": r.get("fulljournalname", ""),
                         "pubdate": r.get("pubdate", ""),
                         "authors": [a["name"] for a in r.get("authors", [])][:3]})
        all_out[name] = {"query": term, "top": rows}
        print(f"{name}: {len(rows)} 条；首条 {rows[0]['pmid'] if rows else '-'} | {rows[0]['title'][:70] if rows else ''}")
    with open("docs/pubmed_sources.json", "w", encoding="utf-8") as f:
        json.dump(all_out, f, ensure_ascii=False, indent=2)
    print("written docs/pubmed_sources.json")
    return 0


if __name__ == "__main__":
    sys.exit(main())
