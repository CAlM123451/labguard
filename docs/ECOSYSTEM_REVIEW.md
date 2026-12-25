# 生态查重与增量（Ecosystem Review）

> 检索日期：2026-12-25 ｜ 工具：`moon search`（mooncakes.io）＋ GitHub 检索

## 1. 检索了什么

对以下关键词在 mooncakes.io 上做了 `moon search`（按下载量排序，各取前 6~8 条）：

`clinical` `medical` `lab` `laboratory` `health` `chemistry` `blood`
`reference-range` `critical-value` `lab-result` `clinical-lab-qc`

## 2. 找到的相邻项目（都不撞车）

| 包 | 做什么 | 与 labguard 的关系 |
|---|---|---|
| `impart563/clinical-lab-qc` v0.2.0 | 临床检验**室内质控（IQC）**：Westgard 规则（1-2s/1-3s/2-2s/R-4s/4-1s/10x）回放、Levey–Jennings 图 | **质控**（过程质量），不是「单份检验结果的参考区间判定 / 危急值」，无重叠 |
| `CCllff-jpg/moondicom` v0.1.2 | DICOM Part 10 元数据解析、校验、脱敏 | 医学**影像**格式，与检验值无关 |
| `ljlljl678/moonbit-deid` v0.1.2 | 中英文临床文本 PHI 检测/替换/审计 | 隐私脱敏，与检验判定无关 |
| `plhjbg/moonbit-hl7v2` v0.1.3 | HL7 v2 医疗消息解析（LIS/HIS 通信） | 消息**传输格式**，不做判定 |
| 其他命中的 `moonbit-chemreport`、`moonbit-adsorption` 等 | 化工/吸附计算 | 领域不同 |

**结论**：mooncakes 上**没有**「检验参考区间解析 + 低/正常/高判定 + 危急值识别 + 中国参考区间表 + 临床派生计算」这一组合的包。
`reference-range` / `critical-value` 两个关键词下，`CAlM123451/labguard` 是唯一命中。

## 3. 相对生态的增量（可量化）

| 能力 | 生态现状 | labguard 提供 |
|---|---|---|
| 参考区间**文本解析** | 无同类包 | `3.5-5.5`、`~`/`—`/`–`、`<`/`<=`/`≤`、`>`/`>=`/`≥`、负数区间、全角归一化、千分位 |
| 低/正常/高判定 + 可复核依据 | 无 | `judge_value` / `judge_item`（含开闭边界语义） |
| 危急值规则 | 仅 `clinical-lab-qc` 的**质控**规则（不同概念） | **21 条**危急值规则，每条带 `source` 出处、名称别名与排除项（尿钾/糖化血红蛋白/肌酐清除率/尿 pH/EtCO2 等） |
| 单位换算 | 无 | 15+ 种单位键（`mg/dL`、`g/dL`、`ng/L`、`/uL`、`kPa` 等），换算后原因里标「换算为 …」 |
| 中国参考区间表 | 无 | **WS/T 404 全系列 + WS/T 780-2021** 数据表，15 个分析物，按年龄/性别查询，每条带标准号 |
| 临床派生计算 | 无 | CKD-EPI 2021 eGFR、Payne 校正钙、阴离子间隙、血浆渗透压、A-a 梯度、PaO2/FiO2 |
| 安全降级 | 无 | 单位不匹配 / 缺参考上限 / 数值非数字 → 「需核实」或「无法判定」，不猜不误报 |

## 4. 与通用工具（非 MoonBit）的对照

Python 生态有 `pandas` 等做数值比较，但**没有**把「参考区间文本解析 + 危急值规则 + 中国国标区间 + 可追溯出处」做成可复用库的成熟方案；
临床信息系统里的危急值多为各院硬编码。labguard 把这套规则做成**带出处、可测试、可扩展**的 MoonBit 库与 CLI。
