# CDL 层（临床决策阈值）—— MoonBit 产品化

> 上一轮（`CDL_VS_RI.md`）证明「RI 异常 ≠ 得病」；这一轮把 **CDL 层**做进库：
> 内置 5 条带出处的 CDL 规则，`assess_cdl` + CLI `labguard cdl`。
> 文献：**IFCC C-RIDL**（Ozarda 2018, PMID 30047297）；**ADA Standards of Care 2024**（PMID 38078589）。

## 内置 CDL（5 条，带出处）

| id | 规则 | 阈值 | 出处 |
|---|---|---|---|
| `cdl_glucose_dm` | 空腹血糖·糖尿病 | ≥7.0 mmol/L | ADA 2024 |
| `cdl_glucose_ifg` | 空腹血糖·IFG | 5.6–6.9 mmol/L | ADA 2024 |
| `cdl_hba1c_dm` | HbA1c·糖尿病 | ≥6.5% | ADA 2024 |
| `cdl_urate_gout` | 血尿酸·高尿酸血症 | >420 μmol/L | 中国痛风指南 2019 |
| `cdl_ldl_high` | LDL-C·升高 | ≥3.4 mmol/L | 中国血脂指南 2016 |

## API / CLI

```moonbit
@labguard.assess_cdl("血糖", 7.2, "mmol/L")   // → CdlHit? { rule_id:"cdl_glucose_dm", message, source }
@labguard.list_cdl_rules()                    // 5 条（id/label/desc/source）
```
```
$ labguard cdl 血糖 7.2 mmol/L
CDL 命中：空腹血糖·糖尿病
  空腹血糖 7.2 ≥ 7.0 mmol/L（ADA 糖尿病诊断阈值）
  出处：ADA Standards of Care 2024 (PMID 38078589)
$ labguard cdl --list
cdl_glucose_dm  空腹血糖·糖尿病  ≥7.0 mmol/L  ADA ...
```

## 与「参考区间判定」的区别（一句话）
- `judge`：这个值**在不在健康人群 95% 里**（RI 语义）；
- `assess_cdl`：这个值**是否达到疾病/干预阈值**（CDL 语义）；
- **两者不互替**（`docs/CDL_VS_RI.md`：NHANES 血糖 RI 异常 19.5% vs CDL 9.65%，RI 异常者仅 49.4% 达 CDL）。

## 坦白（发现的 bug 已修）
- **`尿酸` 条件写错**：`k.contains("尿酸") && !k.contains("尿")` 恒假（「尿酸」以「尿」开头）→ 改为 `k.contains("尿酸") && !k.contains("尿尿酸")`。
- 只覆盖 5 条内置 CDL（不是完整 CDL 库；是「CDL 层」的演示 + 可扩展表）。
