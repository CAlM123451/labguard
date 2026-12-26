# 规则 → PubMed 文献（自动检索 + 人工审核）

> 来源：`scripts/rule_refs_lookup.py`（NCBI E-utilities esearch+esummary，key 在仓库外 `~/.labguard_ncbi_key`）
> 原始结果：`docs/rule_refs_pubmed.json`（含 query / pmid / title / journal / year）
> **自动检索结果已人工审核**：只保留标题与该规则临床相关者；**查不到合适文献的 5 条如实留空**，不硬凑。

## 选中的 25 条（规则 → PMID）

| 规则 | 选中文献（标题节选） | PMID |
|---|---|---|
| potassium | Acute hyperkalemia management | 39545528 |
| troponin | EACTS expert consensus: perioperative MI after cardiac surgery | 38420786 |
| inr | Correction factor for point-of-care vs lab INR | 28007718 |
| hemoglobin | Aging on anemia tolerance & transfusion thresholds | 31129009 |
| platelet | Hematologic dysfunction criteria in critically ill children (PODIUM) | 34970675 |
| creatinine | KDIGO controversies: kidney disease and heart failure | 41793402 |
| paco2 | PaCO2: a treatable trait in acute respiratory failure | 42200061 |
| pao2 | Systemic oxygen utilization in severe COVID-19 respiratory failure | 33707902 |
| calcium | Low serum calcium & prognosis in pulmonary thromboembolism | 35297140 |
| lactate | Lactic acidosis as a facilitator of oxyhemoglobin dissociation | 8045820 |
| ammonia | Ammonia in liver disease: diagnostic utility… | 43028562 |
| bilirubin | Bronze baby syndrome and risk of kernicterus | 16188824 |
| ck | Diagnosis and management of rhabdomyolysis (CPK) | 31090905 |
| amylase | Acute pancreatitis complications & prediction model | 40554769 |
| d_dimer | Age-adjusted D-dimer threshold to rule out PE | 38343070 |
| wbc | Leukocytosis & CRP predicting severe COVID-19 (meta-analysis) | 32533986 |
| aptt | **APTT critical value establishment in 4 reagent/instrument systems** | 38935318 |
| ionized_calcium | Hypocalcemia in critical care: narrative review | 39395659 |
| chloride | Hypochloremia in critically ill patients | 22701359 |
| magnesium | Standardization of serum magnesium reference ranges | 35689124 |
| alt | Evaluation of abnormal liver biochemical test results | 41831501 |
| ast | （同上，肝功评估综述） | 41831501 |
| procalcitonin | Biomarkers for detecting sepsis and systemic infection | 33198109 |
| nt_probnp | Natriuretic peptides for acute heart failure: meta-analysis | 35697365 |
| phosphorus | Hypophosphatemia in critically ill patients | 23265292 |

## 第七批（40 条）新增文献

| 规则 | 选中文献 | PMID |
|---|---|---|
| myoglobin | Acute kidney injury due to rhabdomyolysis and renal replacement therapy | 25043142 |
| ckmb | A Case of Pseudo-Elevation of CK-MB without Myocardial Infarction | 39506575 |
| hematocrit | Transfusion thresholds for guiding red blood cell transfusion (Cochrane) | 34932836 |
| rbc | ICSH Recommendations for identification, diagnostic value, … | 34431220 |
| pt | Prothrombin Time | 31334989 |

## 未找到合适文献的 5 条（如实留空，不硬凑）

`sodium`、`glucose`、`ph`、`fibrinogen`、`bicarbonate` —— 自动检索返回的 top 结果与规则不相关
（例如血糖命中「会议摘要集」、血钠命中「血管内治疗」），**我们宁可不写，也不塞错文献**。

## 重要边界

- 这些文献是「**该规则临床相关性的线索**」，**不是**「该阈值数字的原始出处」；
- 每条规则的**阈值出处**仍以 `labguard rules-src` 的 `source` 为准（重庆共识 / 2023 速查表 / OHSU 等）；
- 检索词与结果原样保存（`rule_refs_pubmed.json`），可复核；
- 人工审核标准：标题须直接涉及该分析物的危急值/阈值/临床管理；会议摘要集、动物研究、无关疾病一律剔除。
