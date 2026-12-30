# labguard v0.12.0 发布说明

> 2026-12-30 ｜ `moon add CAlM123451/labguard@0.12.0` ｜ 上一版：[v0.11.0](https://github.com/CAlM123451/labguard/blob/main/docs/RELEASE_NOTES_0.11.0.md)

0.11.0 之后的增量：**危急值规则 40 → 42 条**、**新增 3 个临床计算（CKD 三件套）**、
**单位/全角/BUN 口径 10 类修复**、**边界扫描 24 → 59 个阈值（236 个边界点 0 mismatch）**、**单位扫描 31 条**。
测试 396 → **450**，三包覆盖率仍 **100%**（3388/3388）。

---

## 一、新增 / 变更

### 危急值规则 40 → 42 条

| 新增规则 | 阈值 | 出处 |
|---|---|---|
| 甘油三酯 triglyceride | ≥ 11.3 mmol/L | 《2023 检验科危急值速查表》 |
| 中性粒细胞绝对值 ANC | < 0.5 ×10⁹/L | 《2023 检验科危急值速查表》 |

（其余 40 条不变：血钾/血钠/血糖/肌钙蛋白/INR/血红蛋白/血小板/肌酐/血气 pH·PaCO2·PaO2/血钙/
乳酸/血氨/胆红素/CK/淀粉酶/D-二聚体/纤维蛋白原/WBC/APTT/离子钙/碳酸氢盐/血氯/血镁/
ALT/AST/降钙素原/NT-proBNP/无机磷/总蛋白/白蛋白/尿素/尿酸/胆碱酯酶/肌红蛋白/CK-MB/红细胞压积/红细胞/凝血酶原时间）

### 新增临床计算（CKD 三件套 + 其他）

| 函数 | 算什么 |
|---|---|
| `egfr_cys` | eGFR（CKD-EPI 2021 **胱抑素 C** 公式） |
| `egfr_crcys` | eGFR（**肌酐 + 胱抑素 C** 联合式） |
| `hba1c_ngsp_to_ifcc` / `hba1c_ifcc_to_ngsp` | HbA1c NGSP(%) ↔ IFCC(mmol/mol) 互转 |
| `ldl_friedewald` | LDL-C（Friedewald 估算，TG < 4.5 才可用） |
| `corrected_sodium` | 校正血钠（高血糖时） |
| `urine_protein_24h` / `urine_protein_grade` | 24h 尿蛋白定量 + 分层 |
| `calcium_phosphate_product` | 钙磷乘积（CKD-MBD） |
| CLI `calc egfr_cys` / `egfr_crcys` / `hba1c-ifcc` / `ldl` / `urine-protein` / `ca_p_product` | 对应子命令 |

### 单位 / 全角 / BUN 口径：10 类修复（[docs/UNIT_SCAN.md](https://github.com/CAlM123451/labguard/blob/main/docs/UNIT_SCAN.md)）

本轮抓到 **10 类真 bug**（[docs/BUGS_FOUND.md](https://github.com/CAlM123451/labguard/blob/main/docs/BUGS_FOUND.md) #34–#43），都是「换一种写法就暴露」的类型：

| 组 | 之前的问题 | 修复 |
|---|---|---|
| A. 全角 | `６.８ ｍｍｏｌ／Ｌ` 单位不识别 → 需核实；全角名称不命中 | `to_halfwidth()` 入口层统一归一（全角 ASCII → 半角） |
| B. 红细胞单位 | `×10^6/μL` 被 ÷1e6 → 5.0 算成 0.000005 → **误报危急值** | 单位归一化识别 `×10^6/μL`/`×10⁶/μL`/`×10¹²/L` |
| C. BUN 口径 | `BUN 4.0 mg/dL` 按尿素 ÷6 → 0.67 → **误报 ≤1.1**；`BUN 90` 反而漏报 | BUN mg/dL 用 ÷2.8；尿素 mg/dL 用 ÷6 |
| D. 其他误报/漏报 | 经皮/粪便/有核/G6PD/FDP/磷脂误报；高敏肌钙蛋白漏报 | 名称匹配加排除项 + 高敏肌钙蛋白别名 |

### 验证（可复现）

| 项 | 结果 | 复现 |
|---|---|---|
| 测试 | **450 × 4 后端** 全绿 | `moon test --deny-warn --target all` |
| 覆盖率 | **100%**（三包 3388/3388） | `moon coverage report -f summary -p ...` |
| **边界扫描** | **59 阈值 × 4 偏移 = 236 点，0 mismatch** | `python scripts/boundary_scan.py` |
| **单位扫描** | **31 条断言 31/31** | `python scripts/unit_scan.py` |
| CI | check + build（`--target all`、`native --release`）+ test + 覆盖率按包 + 边界扫描 + 对拍 + fuzz + parity | `.github/workflows/stable_check.yml` |

---

## 二、怎么用

```bash
# 库（mooncakes 0.12.0）
moon add CAlM123451/labguard@0.12.0

# 新规则
labguard rules                       # 42 条
labguard calc egfr_cys 1.2 55 M     # CKD-EPI 2021 胱抑素 C
labguard calc hba1c-ifcc 6.8        # NGSP → IFCC
labguard calc ldl 5.5 1.2 1.8       # Friedewald
```

---

## 三、局限（同 0.11.0）

- 危急值阈值国内无统一标准 → 每条带 `source`，**以本院经医务科批准为准**；
- 参考区间需按 WS/T 402 验证后使用（`labguard validate`）；
- **CPS / RCV 是预警辅助指标，不是诊断**；
- 校准/样本量参数（CVi/CVa/TEa）要按本实验室实测填。
