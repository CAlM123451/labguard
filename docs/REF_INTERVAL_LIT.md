# 参考区间的原始文献（B：建立 / 验证 / 方法）

> 来源：`scripts/ref_interval_lit.py`（NCBI E-utilities，key 在仓库外 `~/.labguard_ncbi_key`）
> 原始结果 `docs/ref_interval_lit.json`；**自动检索已人工审核**：只保留与「参考区间建立/验证」直接相关者，
> 无合适文献的主题如实留空。（「中国成人参考区间」这一主题没找到直接相关文献 → 留空，不硬凑。）

| 主题 | 文献（节选） | PMID |
|---|---|---|
| 参考区间建立（C28-A3 总体） | Indirect methods for the verification of reference intervals in laboratory medicine（2026） | 42384440 |
| 参考区间间接法（大数据） | Big data and reference intervals（2022） | 34999059 |
| 儿童参考区间（CALIPER） | CALIPER white paper（2017） | 29017389 |
| 儿童参考区间（CALIPER） | Closing the gaps in pediatric laboratory reference intervals: CALIPER database（2012） | 22371482 |
| 老年参考区间 | Reference intervals for 12 clinical laboratory tests — Lolland-Falster（2021） | 33426932 |
| 妊娠期参考区间 | Haptoglobin in pregnancy: trimester-specific RI（2025） | 40037777 |
| 妊娠期甲状腺 | TSH and FT4 Reference Intervals in Pregnancy（2022） | 35861700 |
| **参考区间验证（WS/T 402 方法）** | **Verification of reference intervals in routine clinical laboratories（2018）** | **29729142** |
| 生物学变异 | Biological variation: recent development and future challenges（2023） | 36537071 |
| 个体化参考区间 | Personalized reference intervals — statistical approaches（2022） | 34894385 |
| 参考值标准化（PT/INR） | Standardization of Prothrombin Time/INR（2021） | 32979036 |
| eGFR 方程 | Comparison of equations for estimating GFR in screening for CKD（2017） | 29262800 |

## 怎么对应到本库

| 本库功能 | 对应文献 |
|---|---|
| `validate_interval`（WS/T 402 验证：20 名 ≤2 / >20 名 ≤10%） | **29729142**（常规实验室参考区间验证的实践）、**42384440**（间接法验证） |
| `interval_table()` 儿童档（WS/T 780-2021） | **29017389 / 22371482**（CALIPER 儿童参考区间） |
| 老年/妊娠参考区间（未来扩展） | **33426932 / 40037777 / 35861700** |
| 生物学变异 / CVi / RCV | **36537071 / 34894385** |
| 参考区间标准化 | **32979036**（PT/INR） |

> 注：这些是「方法学与背景」的文献线索，用于评审/阅读参考；本库的**数值**仍以 WS/T 404/780 原文为准。
