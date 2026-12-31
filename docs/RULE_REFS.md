# 规则 → PubMed 文献（自动检索 + 人工审核）

> 来源：`scripts/rule_refs_lookup.py`（NCBI E-utilities esearch+esummary，key 在仓库外 `~/.labguard_ncbi_key`）
> 原始结果：`docs/rule_refs_pubmed.json`（含 query / pmid / title / journal / year）
> **自动检索结果已人工审核**：只保留标题与该规则临床相关者；审核标准见文末。
>
> **42/42 条规则全部有文献**（25 + 5 + 12）。原先留空的 5 条（`sodium` `glucose` `ph` `fibrinogen` `bicarbonate`）
> 在 0.14.0 用更精确的检索词重新检索并人工审核入选 —— 不是「补空位」，每篇都核对过标题/期刊与规则临床相关。

## 第一批：选中的 25 条（规则 → PMID）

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

## 第七批：新增 5 条（40 条规则时）

| 规则 | 选中文献 | PMID |
|---|---|---|
| myoglobin | Acute kidney injury due to rhabdomyolysis and renal replacement therapy | 25043142 |
| ckmb | A Case of Pseudo-Elevation of CK-MB without Myocardial Infarction | 39506575 |
| hematocrit | Transfusion thresholds for guiding red blood cell transfusion (Cochrane) | 34932836 |
| rbc | ICSH Recommendations for identification, diagnostic value, … | 34431220 |
| pt | Prothrombin Time | 31334989 |

## 第八批：补齐 12 条（42 条规则全量覆盖，0.14.0）

| 规则 | 选中文献 | 期刊 | PMID |
|---|---|---|---|
| sodium | Diagnosis and Management of Hyponatremia: A Review | JAMA 2022 | 35852524 |
| glucose | Diabetic emergencies — ketoacidosis, hyperglycaemic hyperosmolar state and hypoglycaemia | Nat Rev Endocrinol 2016 | 26893262 |
| ph | The arterial blood gas algorithm: Proposal of a systematic approach to analysis of acid-base disorders | Rev Esp Anestesiol Reanim 2020 | 31826801 |
| bicarbonate | Etiology and Management of Acute Metabolic Acidosis: An Update | Kidney Blood Press Res 2020 | 32663831 |
| fibrinogen | Global practice and challenges in the diagnosis and management of disseminated intravascular coagulation (ISTH SSC) | J Thromb Haemost 2026 | 41655787 |
| total_protein | Hypoproteinemia as a factor in assessing malnutrition and predicting survival on hemodialysis | J Artif Organs 2019 | 30852693 |
| albumin | Hypoalbuminemia: Pathogenesis and Clinical Significance | JPEN 2019 | 30288759 |
| urea | Can we rely on blood urea nitrogen as a biomarker to determine when to initiate dialysis? | CJASN 2006 | 17699303 |
| uric_acid | Tumor Lysis Syndrome | Adv Chronic Kidney Dis 2021 | 35190110 |
| cholinesterase | Management of acute organophosphorus pesticide poisoning | Lancet 2008 | 17706760 |
| triglyceride | Hypertriglyceridemia and acute pancreatitis | Pancreatology 2020 | 32571534 |
| anc | Diagnosis and management of neutropenia in adults: Expert guidance | Br J Haematol 2026 | 42366919 |

审核备注（如实记录取舍）：

- `albumin`：自动检索 top 命中是**兽医**期刊（Vet Clin North Am Small Anim Pract），已弃用，改选人类医学期刊 JPEN 的低白蛋白血症综述；
- `glucose`：血糖规则的危急值是**低血糖**（<2.8 mmol/L），选的是糖尿病急症综述（含低血糖章节），不是高血糖文献；
- `uric_acid`：阈值 ≥900 μmol/L 对应肿瘤溶解综合征/重度高尿酸，选 TLS 综述；
- `urea`：较真——BUN 能否作为透析启动指标本就有争议，选的就是这篇「Can we rely on…」，与「文献是线索不是阈值出处」的口径一致。

## 重要边界

- 这些文献是「**该规则临床相关性的线索**」，**不是**「该阈值数字的原始出处」；
- 每条规则的**阈值出处**仍以 `labguard rules-src` 的 `source` 为准（重庆共识 / 2023 速查表 / OHSU 等）；
- 检索词与结果原样保存（`rule_refs_pubmed.json`），可复核；
- 人工审核标准：标题须直接涉及该分析物的危急值/阈值/临床管理；会议摘要集、动物研究、无关疾病一律剔除；
- 历史上 5 条曾留空（`sodium`/`glucose`/`ph`/`fibrinogen`/`bicarbonate`），0.14.0 已用更精确的检索词补齐 —— 留此记录以便追溯。
