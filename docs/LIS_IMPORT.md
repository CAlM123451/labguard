# 接入 LIS / 仪器「测完」的数据（LIS_IMPORT）

> labguard **不做测量**；它要能接住仪器/LIS 测完给的数据。支持两种主流形态：
> **HL7 v2 ORU**（检验结果消息）和 **CSV 导出**（LIS 报表）。CLI：`labguard import <文件>`。

## 1. 支持什么

| 输入 | 形态 | 字段 |
|---|---|---|
| **HL7 v2 ORU^R01** | 文本（`.hl7` / 含 `OBX|` 的文本） | `OBX|序号|类型|观察标识(编码^名称^体系)||值|单位|参考范围|标志` |
| **CSV 导出** | 首行表头 `code,name,value,unit,range`（列名大小写/中英文均可；缺列也行） | 无表头时退回 4 列 `名称,数值,单位,参考范围` |

**两种都做同一件事**：解析 → `Array[LabItem]` → 走原来的 `analyze`（判定 + 危急值 + CPS）。
**只有 LOINC 码没有名称**时（`2823-3`）会按内置 43 码表换成中文名（`loinc_to_name`）。

## 2. 用法

```bash
# HL7 v2 ORU（示例：6 条 → 危急值 4 项）
moon run cmd/main -- import examples/sample_lis_hl7.hl7

# CSV 导出（示例：4 条 → 危急值 3 项）
moon run cmd/main -- import examples/sample_lis_export.csv

# 带年龄/性别 → 派生 eGFR/校正钙/AG/渗透压
moon run cmd/main -- import examples/sample_lis_hl7.hl7 --age 62 --sex M
```

库 API：
```moonbit
let (items, kind) = @labguard.import_lis_text(text)   // kind = "hl7" / "csv"
let report = @labguard.analyze(items)
```

## 3. 实测输出（HL7 示例）

```
导入 hl7：6 条
共 6 项：正常 2，偏高 4，偏低 0，无法判定 0
  血清钾 6.8 mmol/L  [3.5-5.3]  高↑
  血清钠 140 mmol/L  [137-147]  正常
  血清肌酐 850 μmol/L  [57-97]  高↑
  血清总钙 2.3 mmol/L  [2.11-2.52]  正常
  血糖 27.75 mmol/L  [3.9-6.1]  高↑
  肌钙蛋白I 0.6 ng/mL  [<0.04]  高↑

危急值 4 项：
  ! 血钾：血清钾 6.8 mmol/L —— 高于 6.0 mmol/L
  ! 肌酐：血清肌酐 850 μmol/L —— 高于 707 μmol/L
  ! 血糖：血糖 27.75 mmol/L —— 高于 22.2 mmol/L
  ! 肌钙蛋白I：肌钙蛋白I 0.6 ng/mL —— 超参考上限 15 倍
```

## 4. 新增的 LOINC→中文名 映射（43 码）

在原有 34 个「区间表分析物」之外，补了 8 个「规则表有、区间表没有」的常见项（用 LOINC API 校验过）：
`10839-9 肌钙蛋白I` · `718-7 血红蛋白` · `777-3 血小板` · `6690-2 白细胞` · `2524-7 乳酸` · `16362-6 血氨` · `48066-5 D-二聚体` · `1994-3 离子钙`。

## 5. 边界（诚实）

- 不解析 HL7 转义（`\F\` 等）与多行 OBX 续行（`OBX` 后 `NTE` 等）；
- 不做患者标识/时间等「元数据」的解析（只看 OBX 的 4 个字段：标识、值、单位、参考范围）；
- OBX-7 参考范围为空 → 判定会「无法判定」；可配合 `--age/--sex` + 国标补全（后续可加 `import --ref`）；
- 仍**不替代 LIS 报告流程**、不做危急值弹窗。
