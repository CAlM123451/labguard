# 第二个公开数据源：UCI HCV（615 名埃及患者）

> **为什么加它**：PhysioNet（MIMIC-IV）**按地区限制**（我们网络下 `Data Not available in your region`），
> 且 credentialing 门槛高。UCI 的 **HCV 数据集**（id=571，**CC BY 4.0**）**无需申请、可直接下载**，
> 且含 **ALB/ALP/ALT/AST/BIL/CHE/CREA/GGT/PROT** —— 正好对应我们的 8 条规则 + 6 个参考区间。

## 数据

- 来源：UCI ML Repository `id=571`（Hepatitis C Virus for Egyptian Patients），CC BY 4.0
- 规模：**615 名**（Blood Donor 533 / Hepatitis 24 / Fibrosis 21 / Cirrhosis 30 / suspect 7）
- 字段：Age, Sex, ALB, ALP, ALT, AST, BIL, CHE, CHOL, CREA, GGT, PROT
- 副本：`docs/hcv_sample.csv` ｜ 脚本：`scripts/hcv_screen.py` ｜ 结果：`docs/hcv_screen.json`

## 实测（615 人 × 9 项 = 5,514 条）

| 分析物 | n | 危急值 | 高 | 低 |
|---|---|---|---|---|
| 白蛋白 | 614 | 4 | 5 | 212 |
| 碱性磷酸酶 | 597 | 0 | 9 | 78 |
| 谷丙转氨酶 | 614 | 0 | 50 | 33 |
| 谷草转氨酶 | 615 | 0 | 95 | 10 |
| 总胆红素 | 615 | 0 | 28 | 0 |
| 胆碱酯酶 | 615 | **14** | 0 | 0 |
| 肌酐 | 615 | 1 | 71 | 38 |
| γ-谷氨酰基转移酶 | 615 | 0 | 98 | 25 |
| 总蛋白 | 614 | 0 | 3 | 42 |

危急值明细（真·低值）：白蛋白 14.9 / 19.3 / 20.0 g/L（≤20）、胆红素？、肌酐 1079 μmol/L（>707）、
胆碱酯酶 1.42–2.47 kU/L（= 1420–2470 U/L ≤2500）。

## ⭐ 抓到 1 个单位坑（已修）

**胆碱酯酶在这份数据里是 `kU/L`**（中位 8.26），我一开始按 `U/L` 喂 → **615/615 全部命中危急值**（假警报 100%）！
→ 给 `convert_to_standard("cholinesterase", …)` 加 **kU/L → U/L ×1000** 分支（`8.26 kU/L = 8260 U/L`）；
→ 重跑：CHE 命中从 **615 → 14**（14 个真实低值 1.42–2.47 kU/L）✅

> 教训同 LDH/磷：**单位的「量级差 1000」比「子串」更隐蔽**——数据到手先看量级（中位数像不像正常范围）。

## 用途

- 第二份**真实公开检验数据**（第一份是 NHANES 26,673 行）：HCV 队列里 **肝病指标（ALT/AST/GGT/ALP/CHE/白蛋白/总蛋白）** 的筛查；
- 对 `audit` / `diff` / `validate` 的另一个真实场景（肝病 vs 献血员）。

> 边界：HCV 是**病例对照**（含献血员 + 肝炎/纤维化/肝硬化）→ 不是人群调查，命中率反映「肝病队列」。
> **不是诊断、不替代临床**；数据 CC BY 4.0 引用：Hoffmann et al. (2018) UCI HCV。
