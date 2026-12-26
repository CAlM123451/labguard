# 规则 / 公式的文献出处（REF_SOURCES）

> 每条危急值规则、每个公式都带 `source`；本页是它们的**可核对文献**（PubMed 检索结果来自
> `scripts/pubmed_lookup.py`，原始 JSON 见 `docs/pubmed_sources.json`）。

## 1. 关键公式的原始文献

| 公式 / 方法 | 文献 | PMID |
|---|---|---|
| **RCV = √2·Z·√(CVa²+CVi²)** | Harris EK, Yasaka T. *On the calculation of a "reference change" for comparing two consecutive measurements.* **Clin Chem. 1983;29(1):25-30** | **6848276** |
| **CKD-EPI 2021 eGFR** | Inker LA, et al. *New Creatinine- and Cystatin C–Based Equations to Estimate GFR without Race.* N Engl J Med. 2021;385:1737-1749 | 35038721（相关验证文献） |
| **校正钙（Payne）** | Payne RB, et al. *Interpretation of serum calcium in patients with abnormal serum proteins.* Br Med J. 1973;4:643-6；注：现代有「校正钙无用」的争议（PMID 43055322），本库已在 `CLINICAL.md` 注明 | — |
| **SBE（标准碱剩余）** | Siggaard-Andersen O. *The acid-base status of the blood.* 及后续「Great Trans-Atlantic Acid-Base Debate」（PMID 8332859） | 8332859 |
| **参考区间验证** | CLSI C28-A3；WS/T 402-2012；WS/T 404 系列 | — |
| **阴离子间隙 / 渗透压 / A-a 梯度** | 常用临床化学教科书公式（见 `CLINICAL.md`） | 33620841 / 40336441 等 |

## 2. 危急值阈值（非全国统一 → 逐条带 source）

见 `labguard rules-src` 与 `docs/CLINICAL.md`：
- 《重庆市临床检验危急值管理共识》(2018)：K、Na、Glu、Ca、HGB、PLT、pH、APTT、FIB 等
- 《2023 检验科危急值速查表》（好医师 / 论坛报汇总）：ALT、AST、PCT、NT-proBNP、无机磷、氯、镁、离子钙 等
- OHSU 实验室：离子钙 ≤0.75 / ≥1.62 mmol/L
- 三甲妇幼保健院速查表：CO2 ≤10 / ≥35、血氯 ≤80 / ≥120、血镁（产科）≤0.4 / ≥3.0

> 再次强调：**危急值没有全国统一数值标准**（《检验危急值在急危重病临床应用的专家共识》明确指出），
> 本库每条阈值都带 `source`，**以本院经医务科批准发布的界限为准**。

## 3. 生物变异 CVi（%）

EFLM / Westgard 生物变异数据库的文献近似值（K 4.8、Na 1.0、Cr 5.9、Glu 6.0、HbA1c 1.7 等）：
见 `docs/DELTA.md` 的 CVi 表；正式使用应以本院/EQA 数据为准。

## 4. 参考区间（国标）

- WS/T 404.1/.2/.3/.4/.5/.6/.7/.8/.9-2026 全系列（中国成人）
- WS/T 780-2021（儿童 28 天~18 岁）
- 每条记录带标准号 + LOINC 码（`labguard loinc` 可查 34 个分析物）

## 5. 可复现的文献检索

```bash
python scripts/pubmed_lookup.py          # 10 个主题 × top2 → docs/pubmed_sources.json
python scripts/pubmed_lookup.py --query "reference change value biological variation"
# 有 NCBI API key 更快：export NCBI_API_KEY=xxx（3 req/s → 10 req/s）
```

## 6. 对照文献（预警评分 / Δ检查 / 趋势监测）

| 主题 | 文献 | PMID |
|---|---|---|
| 早期预警评分（NEWS vs SIRS/SOFA/qSOFA） | Expert Rev Anti Infect Ther 2023 | 37450490 |
| NEWS 在急诊识别脓毒症 | Am J Emerg Med 2019 | 30470600 |
| 患者实时质控（PBRTQC）综述 | Clin Chem 2019 | 31263035 |
| 单分析物 Δ 检查规则选择（logistic 回归） | J Appl Lab Med 2024 | 38959067 |
| 生命体征趋势预测恶化（系统评价） | PLoS One 2019 | 30645637 |

**读法**：NEWS/SOFA 是「多变量评分」（把生命体征+检验加权成一个总分），
本库的 `CPS` 是「单分析物离阈值的统计学距离」（RD 步距 + k 次越线概率），
**不替代 NEWS**——两者一个「综合评分」、一个「单项预警」，可互补。
