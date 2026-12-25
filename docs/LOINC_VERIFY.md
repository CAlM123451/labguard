# LOINC 码校验（官方全名）— 34/34

> 数据来源：LOINC 公开检索 API（`https://clinicaltables.nlm.nih.gov/api/loinc_items/v3/search`，**无需登录**）。
> 脚本：`scripts/loinc_verify.py` ｜ 结果：`docs/loinc_verify.json`

## 结果：34/34 通过

| 分析物 | LOINC | 官方全名 |
|---|---|---|
| potassium | `2823-3` | Potassium [Moles/volume] in Serum or Plasma |
| sodium | `2951-2` | Sodium [Moles/volume] in Serum or Plasma |
| chloride | `2075-0` | Chloride [Moles/volume] in Serum or Plasma |
| urea | `3094-0` | Urea nitrogen [Mass/volume] in Serum or Plasma |
| creatinine | `2160-0` | Creatinine [Mass/volume] in Serum or Plasma |
| calcium | `17861-6` | Calcium [Mass/volume] in Serum or Plasma |
| phosphate | `2777-1` | Phosphate [Mass/volume] in Serum or Plasma |
| magnesium | `2601-3` | Magnesium [Moles/volume] in Serum or Plasma |
| ck | `2157-6` | Creatine kinase [Enzymatic activity/volume] in Serum or Plasma |
| ldh | `14804-9` | Lactate dehydrogenase … **by Lactate to pyruvate reaction**（2532-0 已弃用） |
| crp | `1988-5` | C reactive protein [Mass/volume] in Serum or Plasma |
| alt | `1742-6` | Alanine aminotransferase [Enzymatic activity/volume] in Serum or Plasma |
| ast | `1920-8` | Aspartate aminotransferase [Enzymatic activity/volume] in Serum or Plasma |
| alp | `6768-6` | Alkaline phosphatase [Enzymatic activity/volume] in Serum or Plasma |
| ggt | `2324-2` | Gamma glutamyl transferase [Enzymatic activity/volume] in Serum or Plasma |
| total_protein | `2885-2` | Protein [Mass/volume] in Serum or Plasma |
| albumin | `1751-7` | Albumin [Mass/volume] in Serum or Plasma |
| total_bilirubin | `1975-2` | Bilirubin.total [Mass/volume] in Serum or Plasma |
| amylase | `1798-8` | Amylase [Enzymatic activity/volume] in Serum or Plasma |
| iron | `2498-4` | Iron [Mass/volume] in Serum or Plasma |
| prealbumin | `14338-8` | Prealbumin [Mass/volume] in Serum or Plasma |
| transferrin | `3034-6` | Transferrin [Mass/volume] in Serum or Plasma |
| beta2_microglobulin | `83078-6` | Beta-2-Microglobulin [Mass/volume] in Serum or Plasma by Immunoassay |
| ph | `2744-1` | pH of Arterial blood |
| paco2 | `2019-8` | Carbon dioxide [Partial pressure] in Arterial blood |
| pao2 | `2703-7` | Oxygen [Partial pressure] in Arterial blood |
| hco3 | `1963-8` | Bicarbonate [Moles/volume] in Serum or Plasma |
| be | `19235-1` | Base excess standard in Arterial blood by calculation |
| glucose | `2345-7` | Glucose [Mass/volume] in Serum or Plasma（空腹血糖） |
| hba1c | `4548-4` | Hemoglobin A1c/Hemoglobin.total in Blood |
| inr | `6301-6` | INR in Platelet poor plasma by Coagulation assay |
| aptt | `3173-2` | aPTT in Blood by Coagulation assay |
| pt | `5902-2` | Prothrombin time (PT) |
| fibrinogen | `3255-7` | Fibrinogen [Mass/volume] in Platelet poor plasma by Coagulation assay |

## 校验抓到并修正的 5 个错误码（重要）

| 分析物 | 原填（错） | 实际含义 | 改为 | 新码含义 |
|---|---|---|---|---|
| amylase | `2313-9` | 不存在 | **1798-8** | Amylase [Enzymatic activity/volume] in Serum or Plasma |
| prealbumin | `4843-1` | 不存在 | **14338-8** | Prealbumin [Mass/volume] in Serum or Plasma |
| transferrin | `3034-3` | 不存在 | **3034-6** | Transferrin [Mass/volume] in Serum or Plasma |
| beta2_microglobulin | `1959-6` | **Bicarbonate**（不是 β2MG！） | **83078-6** | Beta-2-Microglobulin [Mass/volume] in Serum or Plasma by Immunoassay |
| be | `1960-4` | **Bicarbonate**（不是 BE！） | **19235-1** | Base excess standard in Arterial blood by calculation |

> 这 5 个码是「手工凭记忆填」造成的 —— **用 LOINC API 逐个校验后全部纠正**。
> 教训：**标准码必须用 API 校验，不能靠记忆**（和「危急值阈值不能靠印象」是同一个道理）。

## 说明

- 校验只确认「码合法 + 官方全名」；**不改变**本库阈值/区间数值；
- 官方全名与我们的 label 可能措辞不同（如 LDL 14804-9 带「by Lactate to pyruvate reaction」、glucose 2345-7 是 Serum/Plasma 质量浓度）——以官方全名为准；
- 更多信息：`https://loinc.org/<code>`（如 https://loinc.org/2823-3）。
