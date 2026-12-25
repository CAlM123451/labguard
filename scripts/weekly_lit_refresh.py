#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""E. 每周文献刷新：重跑 PubMed 检索（规则文献 + 参考区间文献），对比上次结果，
增量写 docs/lit_refresh_log.md（只记录「变化」：新增 PMID / 消失的 PMID）。

- 需要 NCBI key（~/.labguard_ncbi_key 或环境变量 NCBI_API_KEY）；缺失时用无 key 模式（3 req/s）。
- GitHub Actions 每周一 03:00 UTC 跑（.github/workflows/weekly_lit.yml）；本地也可手动跑。
- 只写 docs/lit_refresh_log.md（追加一条带日期的记录），不自动改文档正文（避免「自动改内容」风险）。
"""
import datetime
import json
import os
import time
import urllib.parse
import urllib.request

BASE = "https://eutils.ncbi.nlm.nih.gov/entrez/eutils/"
KEY = os.environ.get("NCBI_API_KEY", "").strip()
if not KEY:
    try:
        KEY = open(os.path.expanduser("~/.labguard_ncbi_key"), encoding="utf-8").read().strip()
    except OSError:
        KEY = ""
UA = {"User-Agent": "labguard weekly lit refresh"}

# 与 rule_refs_lookup.py 相同的 30 条规则主题（精简：只重查 RULE_REFS 中已入选项的稳定性）
RULE_QUERIES = {
    "potassium": "hyperkalemia critical value threshold",
    "aptt": "activated partial thromboplastin time critical value heparin",
    "d_dimer": "D-dimer critical value pulmonary embolism threshold",
    "magnesium": "magnesium critical value hypomagnesemia hypermagnesemia",
    "procalcitonin": "procalcitonin sepsis diagnosis threshold",
    "nt_probnp": "NT-proBNP critical value heart failure threshold",
    "alt": "alanine aminotransferase critical value acute liver injury",
    "ammonia": "ammonia critical value hyperammonemia encephalopathy",
}
TOPIC_QUERIES = {
    "RI建立": "reference intervals establishing verifying clinical laboratory C28-A3",
    "RI验证": "verification of reference intervals 20 subjects laboratory",
    "RI间接法": "reference intervals indirect method big data laboratory",
    "儿童RI": "pediatric reference intervals CALIPER",
}


def esearch(term, retmax=3):
    q = {"db": "pubmed", "term": term, "retmode": "json", "retmax": str(retmax), "sort": "relevance"}
    if KEY:
        q["api_key"] = KEY
    u = BASE + "esearch.fcgi?" + urllib.parse.urlencode(q)
    with urllib.request.urlopen(urllib.request.Request(u, headers=UA), timeout=30) as r:
        return json.loads(r.read().decode("utf-8")).get("esearchresult", {}).get("idlist", [])


def main():
    today = datetime.date.today().isoformat()
    state_path = "docs/lit_refresh_state.json"
    prev = {}
    if os.path.exists(state_path):
        prev = json.load(open(state_path, encoding="utf-8")).get("ids", {})
    ids = {}
    for name, term in {**RULE_QUERIES, **TOPIC_QUERIES}.items():
        try:
            got = esearch(term, 3)
        except Exception as e:
            print(f"{name}: ERR {e}")
            got = prev.get(name, [])
        ids[name] = got
        time.sleep(0.35 if KEY else 0.6)
        print(f"{name:<14} {got}")
    # 对比
    added, removed = [], []
    for k, v in ids.items():
        old = set(prev.get(k, []))
        new = set(v)
        for p in sorted(new - old):
            added.append((k, p))
        for p in sorted(old - new):
            removed.append((k, p))
    json.dump({"date": today, "ids": ids}, open(state_path, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
    log_path = "docs/lit_refresh_log.md"
    header = "# 文献刷新日志（每周）\n\n> 由 `scripts/weekly_lit_refresh.py` 生成（GitHub Actions 每周一 03:00 UTC 跑）。\n" \
             "> 只记录「相对上次的变化」（新增/消失的 PMID），不改文档正文。\n\n"
    if not os.path.exists(log_path):
        open(log_path, "w", encoding="utf-8").write(header)
    with open(log_path, "a", encoding="utf-8") as f:
        f.write(f"## {today}\n\n")
        if not prev:
            f.write(f"- 首次运行：记录基线（{len(ids)} 个主题，共 {sum(len(v) for v in ids.values())} 个 PMID）\n\n")
        else:
            if not added and not removed:
                f.write("- 无变化\n\n")
            for k, p in added:
                f.write(f"- 新增：{k} → PMID {p}\n")
            for k, p in removed:
                f.write(f"- 消失：{k} → PMID {p}\n")
            if added or removed:
                f.write("\n")
    print(f"added={len(added)} removed={len(removed)}; log appended to {log_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
