# labguard v0.9.0 发布说明

> 2026-12-26 ｜ `moon add CAlM123451/labguard@0.9.0`

## 亮点

- **30 条危急值规则**（每条带 `source` 出处；`labguard rules-src`）
- **WS/T 404 / 780 中国参考区间表**：34 分析物 / 70 条（按年龄 × 性别），每条带标准号 + **LOINC 码**（34/34 经公开 API 校验）
- **RCV 连续结果显著性**：`rcv_percent` / `delta_check` / `bayesian_rcv_probability`
- **CPS 危急值临近评分（本库原创组合模型）**：`proximity_assess` —— RCV 步距 + k 次复查越线概率（反射原理）
- **临床计算**：eGFR（CKD-EPI 2021）/ 校正钙 / AG（含误差传播）/ 渗透压 / A-a / P:F / HCO3⁻ 推算 / SBE
- **WS/T 402 参考区间验证**：`validate_interval`（20 名 ≤2 / >20 名 ≤10%）
- **文档 26 份**：INDEX / ARCHITECTURE / DESIGN / CLINICAL / ACCEPTANCE / SCREENING / CPS / …

## 验证

| 项 | 结果 |
|---|---|
| 测试 | 215 × 4 后端（wasm / wasm-gc / js / native） |
| 覆盖率 | 100%（1260/1260，`moon coverage`） |
| 对拍 | 1000 组 0 差异 |
| 蒙特卡洛 | 1000 万次（4090 服务器）；假阳性率 ≈ 理论值（μ 判据 0.023pp） |
| 真实数据 | NHANES 2011-2018（26,673 行）+ bootstrap 10,000；148,061 条筛查 → 危急值 0.088% |
| CI | 三系统（ubuntu 全量 + mac/win minimal）success；每周文献刷新（cron） |

## 升级

- 新 API：`fluctuation_scale` / `proximity_steps` / `crossing_probability` / `proximity_grade` / `proximity_assess`；
  `loinc_of` / `analyte_of_loinc` / `list_loinc`；`interval_status` / `interval_status_counts`；
  `aa_gradient` / `pf_ratio` / `hco3_from_ph_paco2` / `standard_base_excess`；`bayesian_rcv_probability`；`anion_gap_with_uncertainty` / `osmolarity_with_uncertainty`；`rcv_sensitivity`
- CLI：`proximity` / `loinc` / `delta` / `validate` / `calc` / `interval` / `rules-src` / `check`

## 已知边界

- 危急值阈值：**国内无统一标准** → 每条带 `source`，以本院经医务科批准为准；
- 参考区间需按 WS/T 402 验证后使用（`validate`）；
- CPS/RCV 为预警辅助指标，**不是诊断**。
