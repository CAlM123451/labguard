# labguard

[![CI](https://github.com/CAlM123451/labguard/actions/workflows/stable_check.yml/badge.svg)](https://github.com/CAlM123451/labguard/actions/workflows/stable_check.yml)
[![mooncakes](https://img.shields.io/badge/mooncakes-0.12.0-blue)](https://mooncakes.io/docs/CAlM123451/labguard)
[![tests](https://img.shields.io/badge/tests-450%20%C3%97%204%20backends-brightgreen)](#)
[![coverage](https://img.shields.io/badge/coverage-100%25%20(3460%2F3460)-brightgreen)](#)
[![license](https://img.shields.io/badge/license-Apache--2.0-blue)](LICENSE)

**医学检验参考值与危急值判定库（MoonBit 库 + CLI）**

> **一句话定位**：**LIS/仪器做「测量 + 报箭头」（执行层）；labguard 做「依据 / 复核 / 特殊人群 / 变化 / 预警」（规则层）** —— 不替代仪器。
> 最能说明差异的一个例子（`labguard audit`）：
> ```
> 复核 4 条：一致 2，不一致 1，未覆盖 1
>   ! 血清钾 5.4 mmol/L：仪器 正常 vs 国标 高（3.5-5.3 mmol/L，WS/T 404.3-2012）
> ```
> 同一份血、两套标准、两个结论 —— 仪器按本院 3.5-5.5 判「正常」，按国标 WS/T 404 是「高」。这种「仪器 vs 国标」的对照，LIS 不会做。
> 详见 [docs/POSITIONING.md](docs/POSITIONING.md) 与 [docs/SCENARIOS.md](docs/SCENARIOS.md)。

> **实测数字（可复现，脚本在 `scripts/`）**：450 测试 × 4 后端 · 库包覆盖率 **100%**（3460/3460）· 边界扫描 59 阈值 236 点 **0 mismatch** · 单位/全角扫描 31 条 **31/31** · 对拍 1000 组 **0 差异** · **JS 接口模糊测试 33,040 次 0 失败** · **CLI↔JS 对拍 2,456 条全一致** · 1000 万次蒙特卡洛偏差 **0.023pp** · 148,061 条真实检验筛查 → 危急值 **0.088%** · NHANES 5,896 人 CPS 临近 **1.81%** · 42 条规则 / 34 分析物 / 70 条区间 · CI 三系统 success · **在线 demo：`demo/site/index.html`**
> 复现：`moon test --deny-warn --target all` · `moon coverage analyze` · `python scripts/cross_check.py 1000` · `node scripts/fuzz_js_api.mjs` · `python scripts/cross_check_js.py 1000`

输入一组检验结果（名称 / 数值 / 单位 / 参考范围），`labguard` 做三件事：

1. **解析参考范围** —— 支持 `3.5-5.5`、`3.5~5.5`、`<5.0`、`<=5.0`、`≤5.0`、`>1.0`、`≥1.0`、负数区间（`-1.0-2.0`）；
2. **判定低 / 正常 / 高** —— 给出等级与可复核的依据（区间、边界、开闭性）；
3. **识别危急值** —— **42 条**常用危急值规则（基础 8 + 血气/血钙 4 + 乳酸/血氨/胆红素/CK/淀粉酶/D-二聚体/纤维蛋白原/WBC/APTT 9 + 离子钙/碳酸氢盐/血氯/血镁 4 + ALT/AST/降钙素原/NT-proBNP/无机磷 5 + 总蛋白/白蛋白/尿素/尿酸/胆碱酯酶 5 + 肌红蛋白/CK-MB/红细胞压积/红细胞/凝血酶原时间 5 + 甘油三酯/中性粒细胞绝对值 2），每条规则带 **出处**（`labguard rules-src`）；遇到**单位不匹配**或**缺参考上限**时输出「需核实」提示，而不是猜测或误报。
4. **中国参考区间表**（按年龄/性别查询）—— **34 个分析物 / 70 条分层记录**：K/Na/Cl/尿素/肌酐/钙/磷/镁/铁/CK/LDH/CRP/前白蛋白/转铁蛋白/β2-微球蛋白 + ALT/AST/ALP/GGT/总蛋白/白蛋白/总胆红素/淀粉酶（WS/T 404 全系列 + WS/T 780-2021 儿童档）+ 血气 pH/PaCO2/PaO2/HCO3/BE + 血糖/HbA1c + 凝血 INR/APTT/PT/纤维蛋白原：`labguard interval ALT 30 M`；`check --ref --age 30 --sex M` 可给空参考范围的条目**自动补全**。
5. **RCV / Δ差异检查** —— 连续结果显著性：`RCV = √2·Z·√(CVa²+CVi²)`，判断「这次 vs 上次」变化是否超出生物+分析波动（`labguard delta 血钾 4.0 4.5`）；内置 16 个项目的文献 CVi 近似值。详见 [docs/DELTA.md](docs/DELTA.md)。
6. **临床派生计算** —— CKD-EPI 2021 eGFR、Payne 校正钙、阴离子间隙、血浆渗透压、A-a 梯度、PaO2/FiO2 氧合指数、HCO3⁻ 推算（Henderson-Hasselbalch）、标准碱剩余 SBE；`check --age 40 --sex M` 会在报告中自动派生（缺项标「未计算：缺 X」）。

> 仅用于检验结果整理与教学演示，**不构成医疗建议**，不能替代医院危急值报告流程。

---

## Feature Matrix（功能矩阵 · 一眼看出做到哪）

| Category | Capabilities |
| :--- | :--- |
| **参考范围解析** | `3.5-5.5` / `3.5~5.5` / `<5.0` / `<=5.0` / `≤5.0` / `>1.0` / `≥1.0`；**负数区间** `-1.0-2.0`；全角字符（`６.８ ｍｍｏｌ／Ｌ`）入口归一；千分位、科学计数法 |
| **判定与依据** | 低 / 正常 / 高 三档 + 可复核依据（区间、边界、开闭性）；**无法判定不猜**（返回 `None` 而非默认正常）；`--slip` 化验单样式 / `--json` / `--md` 三种输出 |
| **危急值规则（42 条）** | 每条带 `source` 出处（`labguard rules-src`）；名称别名 + 排除项（防子串误吃：乳酸/乳酸脱氢酶、白蛋白/前白蛋白…）；**单位不匹配 → 报「需核实」而不是误报**；`≥` / `>` 开闭按出处语意 |
| **中国参考区间表** | **34 分析物 / 70 条**（WS/T 404 全系列 + WS/T 780-2021 儿童档），按**年龄 × 性别**分层；每条带标准号 + **LOINC 码**（34/34 经公开 API 校验）；`--ref` 自动补全空参考范围 |
| **连续结果（RCV / Δ）** | `RCV = √2·Z·√(CVa²+CVi²)`；16 个项目文献 CVi；**不确定度感知 RCV**（u 加进来 → RCV +43%）；贝叶斯尾部概率 |
| **CPS 危急值临近（原创）** | `RD`（离阈值几个波动步）+ `k` 次复查越线概率 `P = 1 − (1 − Φ̄(RD))^k`；A/B/C/D 分级经 **1000 万次蒙特卡洛**校准 |
| **临床计算** | eGFR（CKD-EPI 2021 肌酐 / 胱抑素 C / 联合式）、Payne 校正钙、阴离子间隙（含白蛋白校正）、渗透压、A-a 梯度、PaO2/FiO2、HCO3⁻ 推算、SBE、LDL（Friedewald）、HbA1c NGSP↔IFCC、24h 尿蛋白 + 分层、钙磷乘积、校正血钠、KDIGO CGA 风险 |
| **方法学（15 块）** | LMS · 连续 LMS · BPRI · refineR 间接法 · 样本量 · 参考限 CI（二项秩法）· 转应用（CLSI 20 人规则）· 不确定度 RCV · CDL vs RI · 多变量参考区域（Mahalanobis+χ²）· 多重检验（1−0.95^k / BH-FDR）· Youden/DCA · Harrell-Davis 分位 · 个体性指数 II · 六西格玛 Σ + Bland-Altman |
| **复用件（三包）** | `labguard`（医疗）· `mc`（PCG32 + 6 分布 + 蒙特卡洛 / bootstrap / 置换检验）· `clean`（RFC4180 CSV + 校验 + 稳健离群 + 插补 / 多重插补） |
| **数据接入** | HL7 v2 ORU 解析 · CSV 导出解析 · LOINC→中文名（43 码）· 单位换算（mg/dL、g/dL、kU/L、million/uL、×10^6/μL、mEq/L …） |
| **CLI（25 子命令）** | `check` / `audit` / `diff` / `calc`（13 个公式）/ `interval` / `validate` / `rules` / `rules-src` / `import` / `prior` / `trend` / `mas` / `distfit` / `cooccur` / `lms` / `refci` / `trans` / `rcv-u` / `hd` / `cdl` / `mv` / `mtest` / `youden` / `dca` / `ii` / `sigma` / `ba` / `robust` / `impute` / `clean` / `mc` |
| **在线试算** | 纯 JS 单页（MoonBit → JS，零网络请求）：判定 + CPS + 复核三合一，深色主题 / 4 张统计卡 / 移动端适配 → https://calm123451.github.io/labguard/demo/ |
| **验证与证据** | 450 测试 × 4 后端 · 库包 **100%** 覆盖 · 对拍 1000 组 0 差异 · 1000 万次 MC（0.023pp）· 边界扫描 236 点 0 mismatch · 单位扫描 31/31 · **3.3 万次** JS 模糊测试 · CLI↔JS 对拍 2,456 条 · NHANES 41.9 万条真实数据 → 危急值 0.088% · 5,896 人 CPS 临近 1.81% · 27+ 条修过的 bug |

## ⏱ 3 分钟看懂（先看这个）

| | |
|---|---|
| **是什么** | 临床检验「参考区间 + 危急值」判定库（MoonBit 库 + CLI）：输入 `名称｜数值｜单位｜参考范围` → 低/正常/高 + 危急值 + 临近预警 |
| **现在多大** | **450 测试 × 4 后端** · **三包 100% 覆盖**（3460/3460）· 42 规则 · 34 分析物 / 70 条区间 · 75 份文档 · 0.13.0 候选 |
| **三线架构** | `labguard`（医疗）· `mc`（通用统计模拟）· `clean`（CSV 清洗/校验）—— 同一 module，三个 `moon add` 入口 |
| **方法学 15 块** | LMS · BPRI · refineR · 样本量 · 置信区间 · 转应用 · 不确定度 RCV · HD 分位 · CDL vs RI · 多变量参考区域 · 多重检验 · Youden/DCA · 个体性指数 II · 六西格玛 Σ · Bland-Altman → [docs/METHODS_OVERVIEW.md](docs/METHODS_OVERVIEW.md) |
| **凭什么信** | 对拍 1000 组 0 差异 · 1000 万次 MC 偏差 0.023pp · NHANES 26,673 人 · 6 份公开数据 43 万条 · **3.3 万次模糊测试 0 失败** · **CLI↔JS 对拍 0 差异** · **边界扫描 236 点 0 mismatch** · 43 个已修 bug（15 条证据）→ [docs/EVIDENCE.md](docs/EVIDENCE.md) |
| **在线试** | https://calm123451.github.io/labguard/demo/ |

![labguard 在线 demo](docs/images/demo.png)

> 截图：左输入（检验结果 / CPS / 复核），右结果（4 张统计卡 + 逐条判定 + 危急值 / 需核实 / CPS 临近分区）。

## 持续集成（`.github/workflows/stable_check.yml`）

**三系统（ubuntu / macos / windows）都跑 `test`**，ubuntu 另外跑全量验证：

| Job | 系统 | 跑什么 |
|---|---|---|
| `full` | ubuntu | `moon check --deny-warn` → `moon fmt` 无 diff → **`moon build --target all`** → **`moon build --target native --release`** → `moon test --deny-warn --target all` → `moon info` 接口基线 → 覆盖率（按包）→ 边界扫描 → 单位/全角/BUN 扫描 → **CLI 验收（13 项）** → 对拍 → JS 构建 + fuzz + CLI↔JS parity → bench → RCV/CPS/PRI 模拟验证 |
| `minimal` | macos / windows | `moon check --deny-warn` → `moon fmt` 无 diff → **`moon test --deny-warn --target all`** → **`moon test --target all --release`** |

- **测试 = 450 × 4 后端**（wasm / wasm-gc / js / native），`--release` 模式下再跑一遍（共 8 轮）；
- 依据：验收要求「使用持续集成工具并且覆盖**检查、构建、测试**流程」——三项分别对应 `moon check` / `moon build` / `moon test`；
- 另有 `weekly_lit.yml`：每周一 03:00 UTC 跑 PubMed 文献刷新（只记增删）。

**README 里的代码块是真的会被编译执行**：`labguard/QUICKSTART.mbt.md` 的 8 个 `mbt check` 用例 —— `moon check` / `moon test` 会真实编译并运行它们（当前 450 个测试里有 8 个来自这里）。

## 外部标准与文献（LOINC / ICD-11 / PubMed）

- **LOINC**：34 分析物全部带码（`labguard loinc`）；
- **ICD-11**（WHO 临床表 API，免费无需 key）：24/35 条规则有「危急值对应临床状况」的通用码（`docs/ICD11_MAP.md`；8 条留空不硬凑）；
- **PubMed**（NCBI E-utilities）：`scripts/rule_refs_lookup.py` 35 条规则各查文献，人工审核后 25 条入选（`docs/RULE_REFS.md`），5 条留空；
- **参考区间原始文献**（`scripts/ref_interval_lit.py` → `docs/REF_INTERVAL_LIT.md`）：C28-A3 建立/验证/间接法、CALIPER 儿童、妊娠、老年、生物学变异等 12 篇；
- **每周文献刷新**（`scripts/weekly_lit_refresh.py` + GitHub Actions 每周一 03:00 UTC）：只记「相对上次的增删」，日志 `docs/lit_refresh_log.md`。

## LOINC 映射

34 个分析物都带 **LOINC 码**（如 血清钾 2823-3、肌酐 2160-0、ALT 1742-6）；`labguard loinc` 可查全部；**已用 LOINC 公开 API 逐个校验（34/34，官方全名见 `docs/LOINC_VERIFY.md`）**。

## 引用（Citation）

如果 labguard 对你的教学/研究有帮助，请引用（`CITATION.cff`）：

> 刘富贵. **labguard: 医学检验参考值与危急值判定库（MoonBit 库 + CLI）** v0.12.0. 2026. https://github.com/CAlM123451/labguard

发布说明：当前源码为 **0.13.0 候选版**（尚未发布，见 [0.13.0 候选说明](docs/RELEASE_NOTES_0.13.0.md)）；mooncakes 已发布版为 [0.12.0](docs/RELEASE_NOTES_0.12.0.md)。

## 文档导航

- 真实使用案例 → [docs/USE_CASES.md](docs/USE_CASES.md)（教学 / 科室评审 / 脚本批处理 / RCV / 建-验-用 闭环，全可复制命令）

- 第一次看？→ [docs/INDEX.md](docs/INDEX.md)（按评审维度 01–04 的阅读路径 + 全部文档索引）
- 验收自查 → [docs/ACCEPTANCE.md](docs/ACCEPTANCE.md) ｜ 架构 → [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)
- 与替代方案对比 → [docs/COMPARISON.md](docs/COMPARISON.md) ｜ 验证闭环 → [docs/CROSSCHECK.md](docs/CROSSCHECK.md) / [docs/BUGS_FOUND.md](docs/BUGS_FOUND.md)

## 检验质量工具：六西格玛 Σ + Bland-Altman 一致性

`labguard sigma 7.5 2.0 1.5` → **Σ=3.67 临界**（推荐多规则）；`labguard ba 1,2,3,4,5 1.1,2.1,2.9,4.2,4.8` → **bias -0.02、LoA [-0.34,0.3]、ICC 0.99**。详见 [docs/QUALITY_TOOLS.md](docs/QUALITY_TOOLS.md)。

## 个体性指数 II（Harris 1974）—— 群体区间对个体监测有用吗？

`labguard ii 4.8 12.7` → **II=0.41 → 个体性「低」**（群体参考区间对个体监测有用）；II>1.4 → 需个体化（PRI/RCV）。详见 [docs/II.md](docs/II.md)。

## 阈值评价：Youden 指数 + DCA 决策曲线

`labguard youden 5,6,7,8 --cases ... --controls ...` → **最优截断 7（sens 100%/spec 100%/J=1）**；`labguard dca 7 0.2` → **NB=0.5**（>全治 0.375）。详见 [docs/THRESHOLD_EVAL.md](docs/THRESHOLD_EVAL.md)。

## 多重检验：查 10 项化验，至少 1 项异常的概率 = 40.1%

`labguard mtest 10` → **40.13%**（k=20 → 64.2%）；Bonferroni α/k + BH-FDR（`bh_adjust`）。详见 [docs/MULTIPLE_TESTING.md](docs/MULTIPLE_TESTING.md)。

## 多变量参考区域（Mahalanobis + χ²）

`labguard mv 6 150 4 140 1 1 0.5` → **D²=112（阈值 5.94）→ 超出多变量参考区域**；`mv_ref_2`/`mv_ref_3`（2/3 变量）。详见 [docs/MVREF.md](docs/MVREF.md)。

## CDL 层（临床决策阈值）— MoonBit 产品化

`labguard cdl 血糖 7.2 mmol/L` → **空腹血糖·糖尿病（ADA 2024）**；内置 5 条带出处（血糖 7.0/IFG 5.6–6.9、HbA1c 6.5、尿酸 420、LDL 3.4）。详见 [docs/CDL_API.md](docs/CDL_API.md)。

## 临床决策阈值 vs 参考区间（CDL ≠ RI）—— IFCC 2018

NHANES 空腹血糖（n=24,687）：**RI 异常 19.54% vs CDL（糖尿病）9.65%**；**RI 判异常的人里只有 49.4% 真的达 CDL**；RI 异常但未达 CDL 1,893 人（7.67%）→ **「异常」≠「得病」**。详见 [docs/CDL_VS_RI.md](docs/CDL_VS_RI.md)。

## Harrell-Davis vs 次序统计量 — GPU 验证（**HD 不是万灵药**）

NHANES 当总体 × n=20..200 × 2000 次：**HD 小样本 SD 略小、但覆盖率更差**（白蛋白 n=20：HD 87.55% vs 次序 92.45%）→ **不能靠 HD 把 n 降到 60**；n≥80 后趋同。详见 [docs/HD_VS_ORDER.md](docs/HD_VS_ORDER.md)。

## Harrell-Davis 分位数估计（比次序统计量更平滑）

`labguard hd --file`：n=29 → p=0.025 HD=8.37（次序 8）、p=0.975 HD=240（次序 260）→ 尾部「拉回」；与 scipy 对拍一致。详见 [docs/HARRELL_DAVIS.md](docs/HARRELL_DAVIS.md)。

## 不确定度感知的 RCV（Rigo-Bonnin 2020）

`labguard rcv-u 4.8 1.0 10` → u=U_rel/k=5%、**RCV_u = 19.41%（经典 13.59%，+43%）**；不确定度让「变化显著」的门槛更高（更保守）。详见 [docs/RCV_UNCERTAINTY.md](docs/RCV_UNCERTAINTY.md)。

## 参考区间的转应用验证（CLSI EP28-A3c 的 20 人规则）

`labguard trans <e> <n>`：e≤2 接受 / 3-4 再测 / >4 拒绝；**接受概率**（真实超出率 5%→92.5%，10%→67.7%，20%→20.6%）→ 「20 人验证通过 ≠ 区间一定对」。详见 [docs/TRANSFERENCE.md](docs/TRANSFERENCE.md)。

## 参考限的 90% 置信区间（二项秩法，CLSI EP28-A3c）

`labguard refci --file`：n=120、p=0.025 的 95% CI = **秩区间 [1,10]**（真实覆盖 95.12%）；n=20 时**不存在**；n=400 → [5,18]。详见 [docs/REF_CI.md](docs/REF_CI.md)。

## 参考区间「样本量要多少」— GPU 实验（Wellek 2014 / CLSI n≥120）

NHANES 26,673 人当总体 × 9 种 n × 2000 次抽样：**n=20 覆盖率仅 90.8~92.6%**（不够）；**n=120 → 94.5~95.6%**（够，支持 CLSI）；偏态指标（GGT）需更多样本（hi SD 52→9.95）。详见 [docs/SAMPLE_SIZE.md](docs/SAMPLE_SIZE.md)。

## 间接法参考区间（refineR 思想，Ammer 2021）

**用常规数据（健康+病理混合）估参考区间**：10% 病理时，间接法把「直接法被拉偏」的带回健康值（白蛋白 66.98→51.85 vs 健康 49.32）；**30% 病理时失效**（简化版）。详见 [docs/INDIRECT_REFINER.md](docs/INDIRECT_REFINER.md)。

## 连续 LMS 曲线（L(t)M(t)S(t)，GAMLSS 形态）+ MoonBit 版 LMS

- 连续 LMS（GPU）：肌酐 L 0→−0.75、M 68.9→88.6；GGT 50 岁上界 388（固定 60 过窄）；
- **`labguard/lms.mbt`**：`lms_fit` + `normal_interval` + CLI `labguard lms --file`：**LMS 6.84–287.78 vs 均值±SD −69.17**（下界为负）。
详见 [docs/LMS_CONTINUOUS.md](docs/LMS_CONTINUOUS.md)。

## 站在巨人的肩膀上：LMS 法（Cole 1992）—— 修掉 BPRI 的负下限

**LMS**（Box-Cox 偏态正态，PMID 1518992）在 4090 上 GPU 实现：GGT 的 2.5% 下界从「均值±SD 的 −73.6」变回 **7.65~10.53（全正）**；偏度 L 随亚群变化（肌酐 +0.5→−0.94）。详见 [docs/LMS_METHOD.md](docs/LMS_METHOD.md)。

## 科研报告：BPRI（贝叶斯个体化区间）+ 年龄连续参考区间

- **BPRI**：经验贝叶斯收缩 θ=(μ/τ²+nȳ/s²)/(1/τ²+n/s²) → 8 亚群（年龄×性别）参考区间；**发现 GGT 负下限 = 偏态指标不能套正态 BPRI**；
- **年龄连续区间**（LOESS on GPU）：白蛋白 44.2→41.6、尿酸 290→339、GGT 峰 50 岁 → **固定区间对两端不准**；
- 详见 [docs/RESEARCH_BPRI_AGE.md](docs/RESEARCH_BPRI_AGE.md)。

## 异常共现贝叶斯（COOCCURRENCE · 新算法）

看到某指标异常时「还该看哪些」：`labguard cooccur ALT` → **AST 58.81%（lift 6.22）**、GGT 38.31%。从 NHANES 26,673 人学得；详见 [docs/COOCCURRENCE.md](docs/COOCCURRENCE.md)。

## 清洗 v2：稳健异常值（MAD/Tukey）+ 缺失插补（含多重插补）

`labguard robust --file` → **MAD-z>3.5 判异常 1 个；Tukey 轻度 1 / 极端 1**；`labguard impute --file` → 中位插补；`multiple_impute`（MICE 简化 + Rubin 合并）。详见 [docs/CLEAN_V2.md](docs/CLEAN_V2.md)。

## 三线架构：通用 mc × 清洗 clean × 医疗 labguard

![labguard 三线架构](docs/images/architecture.svg)

同一 module 下三个子包（**不是三个项目，是一个方法论的三层**）：

| 层 | 包 | 内容 | 覆盖 |
|---|---|---|---|
| **通用** | `mc/` | PCG32 随机数、6 分布采样、normal_cdf/ppf、蒙特卡洛 π/积分、bootstrap、置换检验 | 134/134 |
| **清洗** | `clean/` | CSV 健壮解析 + 缺失/离群 + 清洗报告 + **规则校验 validate**（必填/范围/枚举/唯一/非负） | 329/329 |
| **医疗** | `labguard/` | 42 规则 / 34 分析物 70 条区间 / 10 自研算法 / 10 项 GPU 验证 | 2997/2997 |

**三包全 100% 覆盖，450 测试 × 4 后端**。详见 [docs/MC_CLEAN.md](docs/MC_CLEAN.md)。

```bash
moon run cmd/main -- mc pi 200000          # 估计 π
moon run cmd/main -- mc boot 500 1 2 3 4 5 # bootstrap 95% CI
moon run cmd/main -- clean data.csv         # CSV 清洗报告
moon run cmd/main -- validate-csv data.csv  # 数据校验
```

## 为什么做这个

临床上，**危急值报告制度**是卫健委《医疗质量安全核心制度要点》里必须执行的制度；但**全国没有统一的数值标准**——
每家医院按共识和本院实际自定阈值（DB11/T 3024、重庆共识、专家共识都要求「本地化」）。
结果就是：各院 LIS 里规则**硬编码**、口径不一、**没出处、没测试**，改阈值要改代码。

我是一名临床医学专业学生。做 `labguard` 的出发点是：把「检验结果文本 → 可复核的判定」这件事做成
**带出处、可测试、可复用**的工具——参考区间依据 WS/T 404/780（中国人群标准），
危急值每条规则带 `source`，能算的（eGFR/校正钙/AG/渗透压/RCV）都算出来，
**拿不准的（单位不匹配、缺参考上限、数值非数字）就明确说「需核实」而不是猜**。

> 仅用于检验结果整理与教学演示，**不构成医疗建议**，不能替代医院危急值报告流程。

## 30 秒快速开始

```bash
git clone https://github.com/CAlM123451/labguard && cd labguard
moon run cmd/main -- check examples/case_demo.txt --ref --age 62 --sex M
```

你会看到：15 条检验 → 判定（高/低）+ **2 项危急值**（血钾 6.3、乳酸 4.6）+ **4 个派生指标**
（eGFR 34.85 G3b、校正钙 2.29、HCO3⁻ 推算 11.9、SBE −8.42）。

```
危急值 2 项：
  ! 血钾：血清钾 6.3 mmol/L —— 高于 6.0 mmol/L
  ! 乳酸：乳酸 4.6 mmol/L —— 高于 4.0 mmol/L

派生指标：
  * eGFR（CKD-EPI 2021） = 34.85 mL/min/1.73m²（G3b（中重度下降） …）
  ...
```

> 不需要手填参考范围：`--ref` 会按年龄/性别从 **WS/T 404 / 780** 表补全（`血清钾 → 3.5-5.3`）。为避免跨量纲误判，仅空单位或与标准区间同单位的条目会自动补全；其它单位保持「无法判定」，请先明确换算。

## 安装与运行

前置：已安装 [MoonBit 工具链](https://www.moonbitlang.com/download) 与 git。**零外部依赖** —— `moon.mod` 没有 import 任何第三方包（只用 `moonbitlang/core/*`），`moon add` 后不会再拉别的包。

```bash
moon version --all      # 验证工具链
moon check --deny-warn  # 静态检查（零警告）
moon test --target all  # 全部测试（wasm / wasm-gc / js / native）
moon run cmd/main -- check examples/sample.txt
moon run cmd/main -- check examples/sample.txt --json
moon run cmd/main -- check examples/sample.txt --md
moon run cmd/main -- rules
```

作为库引用（mooncakes 已发布版为 `CAlM123451/labguard@0.12.0`）：

```bash
moon add CAlM123451/labguard
```

> 当前仓库源码版本为 **0.13.0 候选版**，尚未发布；执行 `moon add` 仍获取已发布的 0.12.0，待后续正式发布后才会提供 0.13.0。

## CLI 用法

> 退出码：`0` 无危急值 · `2` 发现危急值 · `1` 参数/读文件错误。

```
labguard audit <文件> <年龄> <M|F>            仪器判定 vs 国标判定（5 列：名称|值|单位|仪器判定）
labguard import <hl7|csv 文件> [--age N --sex M|F]   LIS/仪器数据导入（HL7 v2 ORU / CSV）
labguard pri <当前值> <历史值...> [--cvi --cva]     个体化参考区间 PRI
labguard trend <值1> <值2> ... [--cvi --cva]        趋势评分 TrendScore
labguard mas <文件>                                  多指标联合异常评分 MAS
labguard distfit <值1> <值2> ...                    分布拟合 → 推荐参考区间方法
labguard check <文件> --audit --age N --sex M|F   判定 + 复核 一次输出（5 列输入）
labguard diff <项目> <年龄> <M|F> <本院低> <本院高> <值...>   国标 vs 本院 区间差异
labguard check <file> [--json|--md|--slip] [--age N] [--sex M|F] [--ref] [--audit]   判定报告
labguard rules                     列出内置危急值规则（42 条）
labguard rules-src                 列出规则 + 出处（每条 rule 的 source）
labguard calc egfr <肌酐 μmol/L> <年龄> <M|F>                       eGFR（CKD-EPI 2021）
labguard calc corrected_calcium <总钙 mmol/L> <白蛋白 g/L>          校正钙（Payne）
labguard calc anion_gap <Na> <Cl> <HCO3>                            阴离子间隙
labguard calc osmolarity <Na> <血糖 mmol/L> <尿素 mmol/L>           血浆渗透压
labguard calc ca_p_product <总钙 mmol/L> <无机磷 mmol/L>          钙磷乘积（CKD-MBD）
labguard calc hba1c-ifcc <HbA1c %>                               NGSP(%) → IFCC(mmol/mol)
labguard calc urine-protein <尿蛋白 mg/dL> <24h尿量 mL>          24h 尿蛋白定量 + 分层
labguard calc egfr_cys <胱抑素C mg/L> <年龄> <M|F>              eGFR（CKD-EPI 2021 胱抑素 C）
labguard calc egfr_crcys <肌酐> <胱抑素C> <年龄> <M|F>          eGFR（肌酐-胱抑素 C 联合式）
labguard calc ldl <TC> <HDL-C> <TG> mmol/L                    LDL-C（Friedewald 估算，TG<4.5）
labguard calc na-corrected <血钠> <血糖> mmol/L                高血糖校正血钠（Katz 1973）
labguard calc cga-risk <eGFR> <UACR mg/g>                    KDIGO CGA 风险分级
labguard interval <项目> <年龄> <M|F>                               按国标查参考区间（WS/T 404 / 780）
labguard validate <项目> <年龄> <M|F> <值1> <值2> ...             按 WS/T 402 验证参考区间（≥20 个样本）
labguard validate <项目> <年龄> <M|F> --file samples.csv        从 CSV 读样本值
labguard delta <项目> <上次值> <本次值> [--cva N] [--z N]         RCV / Δ差异检查
labguard --version                  显示版本（0.13.0）
labguard --help                     显示帮助
```

`--age/--sex` 给定时，`check` 会在报告末尾**自动派生** eGFR / 校正钙 / AG / 渗透压（缺项标「未计算：缺 X」）；
`--ref` 会用中国标准区间给 `参考范围` 为空的条目**自动补全**（已有 range 的条目保持原样）。仅空单位或与标准区间同单位的条目参与补全；其它单位不会直接与标准区间比较，避免跨量纲误判。

**输入格式**：每行一条检验结果，`|`、Tab 或逗号分隔，四列 `名称 | 数值 | 单位 | 参考范围`。
以 `#` 开头的行与空行会被忽略；只有两列时单位、参考范围留空。

`examples/sample.txt`：

```
# 示例检验结果（| 分隔，每行一条：名称 | 数值 | 单位 | 参考范围）
血钾 | 6.8 | mmol/L | 3.5-5.5
血钠 | 140 | mmol/L | 137-147
血红蛋白 | 92 | g/L | 130-175
血糖 | 500 | mg/dL | 70-99
肌钙蛋白I | 0.6 | ng/mL | <0.04
肌钙蛋白I | 0.2 | ng/mL | 
肌酐 | 850 | μmol/L | 57-111
C反应蛋白 | 待复查 | mg/L | 0-10
血钾 | 2.5 | g/dL | 3.5-5.5
```

**文本输出**（`moon run cmd/main -- check examples/sample.txt`，与 `examples/expected_text.txt` 一致）：

```
共 9 项：正常 1，偏高 4，偏低 2，无法判定 2
  血钾 6.8 mmol/L  [3.5-5.5]  高↑（高于参考范围 3.5-5.5）
  血钠 140 mmol/L  [137-147]  正常（在参考范围内 137-147）
  血红蛋白 92 g/L  [130-175]  低↓（低于参考范围 130-175）
  血糖 500 mg/dL  [70-99]  高↑（高于参考范围 70-99）
  肌钙蛋白I 0.6 ng/mL  [<0.04]  高↑（高于参考范围 <0.04）
  肌钙蛋白I 0.2 ng/mL  []  无法判定
  肌酐 850 μmol/L  [57-111]  高↑（高于参考范围 57-111）
  C反应蛋白 待复查 mg/L  [0-10]  无法判定
  血钾 2.5 g/dL  [3.5-5.5]  低↓（低于参考范围 3.5-5.5）

危急值 4 项：
  ! 血钾：血钾 6.8 mmol/L —— 高于 6.0 mmol/L
  ! 血糖：血糖 500 mg/dL —— 换算为 27.75 mmol/L，高于 22.2 mmol/L
  ! 肌钙蛋白：肌钙蛋白I 0.6 ng/mL —— 超参考上限 15 倍
  ! 肌酐：肌酐 850 μmol/L —— 高于 707 μmol/L

需核实 2 项：
  ? 肌钙蛋白 缺少可解析的参考上限，请补充参考范围后核实危急值
  ? 单位「g/dL」与血钾不匹配，请核实后判定危急值
```

`--json` 输出同结构的 JSON（`examples/expected_json.json`）：

```json
{
  "items": [
    { "name": "血钾", "value": "6.8", "unit": "mmol/L", "range": "3.5-5.5", "level": "high" }
  ],
  "summary": { "total": 9, "low": 2, "normal": 1, "high": 4, "unknown": 2, "critical": 4 },
  "criticals": [
    { "rule_id": "potassium", "label": "血钾", "reason": "高于 6.0 mmol/L", "name": "血钾", "value": "6.8", "unit": "mmol/L" }
  ],
  "verifies": [ "肌钙蛋白 缺少可解析的参考上限，请补充参考范围后核实危急值" ]
}
```

> 上例节选 1 条 item 与 1 条 critical，完整内容见 `examples/expected_json.json`。

`--md` 输出 Markdown 表格，便于直接粘贴到讨论或周报：

```markdown
# 检验结果判定报告

| 项目 | 结果 | 单位 | 参考范围 | 判定 |
| --- | --- | --- | --- | --- |
| 血钾 | 6.8 | mmol/L | 3.5-5.5 | 高↑ |
| 血钠 | 140 | mmol/L | 137-147 | 正常 |
```

## 库 API（`CAlM123451/labguard/labguard`）

| API | 说明 |
|---|---|
| `parse_range(text) -> RangeForm?` | 解析参考范围；非法输入返回 `None` |
| `range_to_text(range) -> String` | 规范化回显（`<=5.0` → `<=5`） |
| `judge_value(value, range) -> Level` | 单值判定：`LowN` / `NormalN` / `HighN` |
| `judge_item(item) -> Judgement?` | 单条判定，附依据文本；值或范围无法解析时 `None` |
| `assess_critical(item) -> CriticalAssessment` | 危急值评估：`hit`（命中） / `verify`（需核实） |
| `convert_to_standard(rule_id, value, unit) -> NormalizedUnit?` | 单位换算到规则标准单位 |
| `normalize_interval_value(name, row, value, unit) -> NormalizedUnit?` | 按国标区间与 BUN 口径换算，异量纲返回 `None` |
| `analyze(items) -> Report` | 批量判定 + 汇总计数 + 危急值清单 |
| `report_to_text(report)` / `report_to_json(report)` / `report_to_markdown(report)` | 文本 / JSON / Markdown 报告 |
| `parse_items(text) -> Array[LabItem]` | 解析 `名称 \| 数值 \| 单位 \| 范围` 文本 |
| `list_critical_rules() -> Array[String]` | 规则清单 |

### 可运行示例（每个都是真测试，`moon test` 会跑）

以下 8 个片段**同时**是 `labguard/QUICKSTART.mbt.md` 里的 `mbt check` 代码块 —— 由 `moon check` / `moon test` 真实编译并执行（不是伪代码）；当前 450 个测试里有 8 个就来自这里：

```mbt check
///| 1) 单条判定：低 / 正常 / 高（开闭边界严格区分）
test "快速上手-判定" {
  assert_eq(@labguard.judge_value(3.49, @labguard.Between(3.5, 5.5)), @labguard.LowN)
  assert_eq(@labguard.judge_value(3.5, @labguard.Between(3.5, 5.5)), @labguard.NormalN)
  assert_eq(@labguard.judge_value(5.51, @labguard.Between(3.5, 5.5)), @labguard.HighN)
  // <5.0 vs <=5.0 在 5.0 处结论不同
  assert_eq(@labguard.judge_value(5.0, @labguard.AtMost(5.0, false)), @labguard.HighN)
  assert_eq(@labguard.judge_value(5.0, @labguard.AtMost(5.0, true)), @labguard.NormalN)
}

///| 2) 一条输入 → 判定 + 危急值（含单位换算）
test "快速上手-危急值" {
  let r = @labguard.assess_critical({
    name: "血糖", value: "500", unit: "mg/dL", range: "70-99",
  })
  match r.hit {
    Some(h) => {
      assert_eq(h.rule_id, "glucose")
      assert_true(h.reason.contains("换算为"))   // 500 mg/dL = 27.75 mmol/L
    }
    None => fail("应命中危急值")
  }
}

///| 3) 单位不匹配 → 不猜，返回 verify
test "快速上手-需核实" {
  let r = @labguard.assess_critical({
    name: "血钾", value: "2.5", unit: "g/dL", range: "3.5-5.5",
  })
  assert_eq(r.hit, None)
  assert_true(r.verify is Some(_))   // 「单位与血钾不匹配，请核实」
}

///| 4) 批量文本 → 报告（三种格式）
test "快速上手-报告" {
  let items = @labguard.parse_items("血钾 | 6.8 | mmol/L | 3.5-5.5\n血钠 | 140 | mmol/L | 137-147\n")
  let report = @labguard.analyze(items)
  assert_eq(report.criticals.length(), 1)
  assert_true(@labguard.report_to_text(report).contains("共 2 项"))
  assert_true(@labguard.report_to_markdown(report).contains("| 血钾 | 6.8 | mmol/L | 3.5-5.5 | 高↑ |"))
}

///| 5) 中国参考区间表：按年龄 × 性别查（WS/T 404 / 780）
test "快速上手-国标区间" {
  match @labguard.lookup_interval("肌酐", 17.0, @labguard.Female) {
    Some(r) => {
      assert_eq(r.low, 39.0)
      assert_eq(r.high, 76.0)
      assert_eq(r.source, "WS/T 780-2021")
    }
    None => fail("应有记录")
  }
}

///| 6) 临床计算：eGFR（CKD-EPI 2021）
test "快速上手-eGFR" {
  match @labguard.ckd_epi_2021(80.0, 40.0, @labguard.Male) {
    Some(r) => {
      assert_true(r.egfr > 109.0 && r.egfr < 111.0)   // ≈110
      assert_true(r.stage.contains("G1"))
    }
    None => fail("应返回 Some")
  }
}

///| 7) RCV：这次 vs 上次变化是否显著
test "快速上手-RCV" {
  match @labguard.delta_check(4.0, 4.8, 1.0, 4.8, 1.96) {
    Some(r) => {
      assert_true(r.significant)     // 4.0→4.8 涨 20% > RCV 13.59%
      assert_eq(r.direction, "up")
    }
    None => fail("应返回 Some")
  }
}

///| 8) WS/T 402 验证：20 名 ≤2 个超出 → 通过
test "快速上手-验证区间" {
  let samples : Array[Double] = [
    4.0, 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 4.7, 4.8, 4.9,
    3.6, 3.7, 3.8, 3.9, 4.0, 4.1, 4.2, 4.3, 4.4, 5.5,
  ]
  let r = @labguard.validate_interval(samples, 3.5, 5.3)
  assert_eq(r.n, 20)
  assert_true(r.pass)
}
```

## 参考范围写法

| 写法 | 解析结果 | 正常条件 |
|---|---|---|
| `3.5-5.5`、`3.5~5.5`、`3.5—5.5`、`3.5 – 5.5` | `Between(3.5, 5.5)` | `3.5 ≤ x ≤ 5.5` |
| `< 5.0`、`<5.0` | `AtMost(5.0, false)` | `x < 5.0` |
| `<= 5.0`、`≤5.0` | `AtMost(5.0, true)` | `x ≤ 5.0` |
| `> 1.0` | `AtLeast(1.0, false)` | `x > 1.0` |
| `>= 1.0`、`≥1.0` | `AtLeast(1.0, true)` | `x ≥ 1.0` |
| `-1.0-2.0`、`-5--1` | 负数区间 | 同区间规则 |

全角 `＜＞．` 与 `～ — – −` 会先归一化；上下限写反（`5.5-3.5`）、空串、`abc` 等返回 `None`，判定结果为「无法判定」。

## 危急值规则（42 条）

| 规则 ID | 项目 | 阈值（标准单位） | 名称匹配（去空白、转小写后） |
|---|---|---|---|
| `potassium` | 血钾 | `<3.0` 或 `>6.0 mmol/L` | 含「血钾」，或等于 `钾` / `K` / `K+`；排除含「尿」 |
| `sodium` | 血钠 | `<120` 或 `>160 mmol/L` | 含「血钠」，或等于 `钠` / `Na` / `Na+`；排除含「尿」 |
| `glucose` | 血糖 | `<2.8` 或 `>22.2 mmol/L` | 含「血糖」/「葡萄糖」，或等于 `GLU` / `BG` |
| `troponin` | 肌钙蛋白 | 超参考上限 5 倍以上 | 含「肌钙蛋白i/t」，或等于 `TNI` / `cTnI` / `hs-cTnI` / `cTnT` / `hs-cTnT` 等（含连字符写法） |
| `inr` | INR | `>3.0` | 含 `inr` 或「国际标准化比值」 |
| `hemoglobin` | 血红蛋白 | `<60 g/L` | 含「血红蛋白」或等于 `HGB` / `HB`；排除「糖化」 |
| `platelet` | 血小板 | `<30 ×10⁹/L` | 含「血小板」或等于 `PLT` |
| `creatinine` | 肌酐 | `>707 μmol/L` | 含「肌酐」或等于 `CREA` / `CR` / `SCR`；排除「清除率」与含「尿」 |
| `ph` | 动脉血气 pH | `<7.20` 或 `>7.60` | 等于 `pH` / `pH值` / `酸碱度` 或含「血气pH」；排除含「尿」（尿 pH） |
| `paco2` | PaCO2 | `<20` 或 `>70 mmHg` | 等于 `PaCO2` / `PCO2` 或含「二氧化碳分压」；排除「呼末」/ `EtCO2` |
| `pao2` | PaO2 | `<40 mmHg` | 等于 `PaO2` / `PO2` 或含「氧分压」；排除「肺泡」 |
| `calcium` | 血钙 | `<1.5` 或 `>3.5 mmol/L` | 含「血钙」/ 等于 `钙` / `Ca` / `Ca2+`；排除「尿」「离子」「游离」 |
| `lactate` | 乳酸 | `>4.0 mmol/L` | 含「乳酸」或等于 `LAC` / `lactate` |
| `ammonia` | 血氨 | `>100 μmol/L` | 含「血氨」或等于 `NH3`；排除含「尿」 |
| `bilirubin` | 总胆红素 | `>342 μmol/L`（婴儿） | 含「总胆红素」或 `TBIL` / `BIL`；排除「直接」「结合」 |
| `ck` | 肌酸激酶 | `>1000 U/L` | 含「肌酸激酶」或 `CK` / `CPK`；排除 `CK-MB`、同工酶 |
| `amylase` | 淀粉酶 | `>1000 U/L` | 含「淀粉酶」或 `AMY`；排除「尿」 |
| `d_dimer` | D-二聚体 | `>10 mg/L FEU` | 含「D-二聚体」或 `D-DIMER` |
| `fibrinogen` | 纤维蛋白原 | `<0.8 g/L` | 含「纤维蛋白原」或 `FIB` |
| `wbc` | 白细胞 | `<2.0` 或 `>30×10⁹/L` | 含「白细胞」或等于 `WBC` |
| `aptt` | APTT | `>150 s` | 等于 `APTT` 或含「活化部分凝血活酶时间」 |
| `ionized_calcium` | 离子钙（游离钙） | `≤0.75` 或 `≥1.65 mmol/L` | 含「游离钙」「离子钙」或 `ICA`；与总钙规则互不误匹配 |
| `bicarbonate` | 碳酸氢盐 HCO3⁻ | `≤10.0` 或 `≥35.0 mmol/L` | 含 `HCO3`/「碳酸氢」/「二氧化碳结合力」；排除含「尿」 |
| `chloride` | 血氯 | `≤80` 或 `≥120 mmol/L` | 含「血氯」「血清氯」或 `Cl`/`Cl-`；排除含「尿」 |
| `magnesium` | 血镁 | `≤0.4` 或 `≥3.0 mmol/L` | 含「血镁」「血清镁」或 `Mg`/`Mg2+`；排除含「尿」 |
| `alt` | 谷丙转氨酶 | `≥1000 U/L` | 含「谷丙转氨酶」「丙氨酸氨基转移酶」或 `ALT`/`GPT` |
| `ast` | 谷草转氨酶 | `≥1000 U/L` | 含「谷草转氨酶」「天门冬氨酸氨基转移酶」或 `AST`/`GOT` |
| `procalcitonin` | 降钙素原 | `≥10 ng/mL` | 含「降钙素原」或 `PCT`/`procalcitonin` |
| `nt_probnp` | NT-proBNP | `≥1000 pg/mL` | 含 `NT-proBNP`/`NTproBNP`/「N端脑利肽」/`proBNP` |
| `phosphorus` | 无机磷 | `≤0.3` 或 `≥2.58 mmol/L` | 含「无机磷」「血清磷」或 `P`/`IP`；排除含「尿」 |
| `total_protein` | 总蛋白 | `≤30` 或 `≥100 g/L` | 含「总蛋白」或 `TP`；排除含「尿」 |
| `albumin` | 白蛋白 | `≤20` 或 `≥80 g/L` | 含「白蛋白」或 `ALB`；排除含「尿」 |
| `urea` | 尿素 | `≤1.1` 或 `≥28.6 mmol/L` | 含「尿素」或 `urea`/`BUN` |
| `uric_acid` | 尿酸 | `≥900 μmol/L` | 含「尿酸」或 `UA`/`uric` |
| `cholinesterase` | 胆碱酯酶 | `≤2500 U/L` | 含「胆碱酯酶」或 `CHE` |
| `myoglobin` | 肌红蛋白 | `≥500 ng/mL` | 含「肌红蛋白」或 `Myo`；排除含「尿」 |
| `ckmb` | 肌酸激酶同工酶 | `≥100 U/L` | 含「肌酸激酶同工酶」或 `CK-MB`/`CKMB` |
| `hematocrit` | 红细胞压积 | `≤20%` 或 `≥60%` | 含「红细胞压积」「红细胞比容」「血细胞比容」或 `HCT` |
| `rbc` | 红细胞 | `≤2.0` 或 `≥6.6 ×10¹²/L` | 含「红细胞」或 `RBC`；排除「压积/比容/尿」 |
| `pt` | 凝血酶原时间 | `≤8` 或 `≥30 s` | 含「凝血酶原时间」或 `PT`；排除 `INR`/「国际标准化」 |
| `triglyceride` | 甘油三酯 | `≥11.3 mmol/L` | 含「甘油三酯/甘油三脂/三酰甘油」或 `TG` / `trig`；排除含「尿」「脂蛋白」「磷脂」 |
| `anc` | 中性粒细胞绝对值 | `<0.5 ×10⁹/L` | 等于 `ANC` / `NEUT#` / `NEU#` / `中性粒细胞#`，或含「中性粒细胞」且含「绝对值/计数」；排除「百分/比率/比例/尿」 |

每条规则都有 `source`（出处，见 `labguard rules-src`）；阈值条款见 `docs/CLINICAL.md`。
**重要**：危急值没有全国统一数值标准（《重庆市临床检验危急值管理共识》/DB11 T 3024 规定的是项目框架与通报要求），
本库阈值为「参考共识 + 常用机构参考」，**请以本院经医务科批准发布的界限为准**。

**单位换算**（换算后命中时，原因里会附带 `换算为 …`）：

- 血钾 `mg/dL` ÷ 3.91；血钠 `mg/dL` ÷ 2.3；
- 血糖 `mg/dL` ÷ 18.018、`g/L` ÷ 0.18016；
- 肌钙蛋白 `ng/L` / `pg/mL` ÷ 1000、`mg/L` × 1000（`μg/L` 与 `ng/mL` 数值相同，不换算）；
- 甘油三酯 `mg/dL` ÷ 88.57；中性粒细胞绝对值 `/uL` ÷ 1000；
- 血红蛋白 `g/dL` × 10、`mg/dL` ÷ 100；
- 血小板 `/uL` ÷ 1000、`/L` 且值 > 1,000,000 时 ÷ 1000；
- 肌酐 `mg/dL` × 88.4、`mmol/L` × 1000；
- PaCO2 / PaO2 `kPa` × 7.50062（→ mmHg）；
- 血钙 `mg/dL` ÷ 4.008、`mEq/L` ÷ 2.0（→ mmol/L）；
- pH 无量纲，接受 `pH` / `pH值` / `酸碱度` 等写法。

单位无法识别 → **不判危急值**，返回「单位「X」与项目不匹配，请核实后判定危急值」；
肌钙蛋白 缺可解析的参考上限 → 返回「需核实」而不是误报。
名称里带 `/` 的比值指标（如 `乳酸/丙酮酸`、`AST/ALT`、`白蛋白/球蛋白`）一律**不判危急值**（比值不是单项浓度）。

## 验证过程发现的真实问题

见 [docs/BUGS_FOUND.md](docs/BUGS_FOUND.md)：6 个真实缺陷（含「血清钾 6.3 不进危急值」、CLI JSON 手工拼接、全角等号）+ 对拍脚本自身 2 个 bug + 文档过期 3 处，全部已修并有回归测试。

## 参考区间的完整闭环：建 → 验 → 用

`scripts/ref_interval_ref.py`（CLSI C28-A3 建区间）→ `validate`（WS/T 402 验证）→ `lookup_interval`/`judge_item`（用）+ NHANES 对照。详见 [docs/CLOSED_LOOP.md](docs/CLOSED_LOOP.md)。

## 第六份 + 数据准入标准

- 新增 UCI **Hepatitis（155 例）**：565 条、危急 0（bili/alb 未达危极）；
- **`docs/DATA_POLICY.md`**：4 条准入标准 + **已吸收 6 份 / 已评估未采用 7 个**（MIMIC 地区限制、UK Biobank 暂停、Heart Disease 无检验指标…）。

## 第四、五份真实数据：UCI BUPA（345）+ ILPD（583）

肝酶/胆红素/蛋白数据：BUPA 1,380 条（危急 0）、ILPD 3,498 条（危急 93：TB 18 / ALT 6 / AST 6 / TP 3 / ALB 60）；TB/ALB 的 mg/dL、g/dL 自动换算。详见 [docs/LIVER_SCREEN.md](docs/LIVER_SCREEN.md)。

## 第三份真实数据：UCI CKD（400 例）

400 例 × 9 项（肌酐/尿素/血糖/钠/钾/血红蛋白/压积/白细胞/红细胞）= 2,985 条 → 危急值 96；**抓到 `million/uL` 单位坑**（需核实 269 → 0）。详见 [docs/CKD_SCREEN.md](docs/CKD_SCREEN.md)。

## 第二份真实数据：UCI HCV（615 例）

615 人 × 9 项（ALB/ALP/ALT/AST/BIL/CHE/CREA/GGT/PROT）→ 危急值 620 条；**CHE 是 kU/L**（抓到单位坑：错按 U/L 会 615/615 全命中，修后 14）。详见 [docs/HCV_SCREEN.md](docs/HCV_SCREEN.md)。

## 真实公开数据验证（NHANES）

用 CDC/NCHS **NHANES 2017-2018**（公共领域、去标识化）的 5896 行生化数据，对照 WS/T 404 区间的跨人群覆盖：
钾 96.7%、钠 92.3%、钙 97.6%、胆红素 98.0%（20-59 岁男性：钾 97.7%、钙 98.9%）——
印证「参考区间必须本地化」；详见 [docs/NHANES_REAL_DATA.md](docs/NHANES_REAL_DATA.md)。

```bash
python scripts/nhanes_analysis.py
```

## NHANES 多周期（2011-2018）+ bootstrap

4 周期 26,673 行；bootstrap 1000 次 95% CI：血钾 95.08% [94.81,95.34]、总钙 97.22%、胆红素 96.90%、肌酐 67.25%。
下载 `scripts/download_nhanes.py`，分析 `scripts/nhanes_multi_cycle.py`，结果 `examples/nhanes_multi_cycle_summary.json`。

## CPS 危急值临近评分（本库原创组合模型）

不只问「离阈值多远」，而问「离阈值还差几个波动步」：**RCV 步距 RD = |阈值−值| / (值·√(CVa²+CVi²)/100)**，配 **k 次复查越线概率（反射原理）**；分级 A/B/C/D。
```bash
moon run cmd/main -- proximity 5.5 6.0        # CPS B（RD=1.85），k=1 越线 3.19%
moon run cmd/main -- proximity 5.5 6.0 --k 4  # k=4 越线 12.15%
```
详见 [docs/CPS.md](docs/CPS.md)。

## 大规模计算（A/B/C）

- **A 敏感性热图**：CVa 0.5–5% × CVi 1–20% 的 50×50 网格，假阳性 4.84–6.10%（对 CVi 不敏感）；
- **B bootstrap**：NHANES 26,673 行 × 10,000 次，CI 宽度与 1000 次几乎相同（由 n 决定）；
- **C 真实人群筛查**：148,061 条 NHANES 检验 → 危急值 131 条（0.088%）、需核实 0。
详见 [docs/SCREENING.md](docs/SCREENING.md)。

## 蒙特卡洛验证（MONTE_CARLO）

用 numpy 合成数据验证 RCV 公式的假阳性率：Z=1.96 → 约 5%、Z=1.65 → 约 10%（20 万次模拟 × 4 项），见 [docs/MONTE_CARLO.md](docs/MONTE_CARLO.md)。

```bash
python scripts/rCV_monte_carlo.py
```

## 对拍验证（CROSSCHECK）

独立 Python 参考实现 vs CLI 逐条比对，随机 1000 组 0 差异（level 0 / 危急值 0），见 [docs/CROSSCHECK.md](docs/CROSSCHECK.md)。

```bash
python scripts/cross_check.py 1000
```

## 性能基准

```bash
moon bench --target native -p CAlM123451/labguard/labguard
```

实测（native release，2026-12-25）：`judge_value` 41.5 ns/次、`parse_range` 2.57 µs/次、`assess_critical` 2.95 µs/次、`lookup_interval` 309 ns/次、`ckd_epi_2021` 216 ns/次。详见 [docs/BENCH.md](docs/BENCH.md)。

## 测试

```bash
moon test --target all
```

当前 **450** 个测试，库包行覆盖率 **100%**（`moon coverage`：2997/2997），四个后端（wasm / wasm-gc / js / native）全部通过：

- 参考范围解析（基本区间、波浪号/破折号/空格、上下限写法、负数区间、非法输入、规范化回显、数字格式化）
- 判定（区间边界、开闭边界、无法解析）
- 危急值（42 条规则的低/高/边界/别名/排除项（含「血清钾/血清钠/血清钙/血清氨/钾离子/钠离子/氯离子/镁离子」）、单位换算、换算说明、单位不匹配需核实、未知项目不误判、出处清单、比值指标不判危急、NaN/Inf 守卫）
- 临床计算（eGFR CKD-EPI 2021 肌酐/胱抑素 C/联合三式 + 分期边界；校正钙；阴离子间隙；渗透压；A-a 梯度；P/F 比值；酸碱状态；钙磷乘积；HbA1c NGSP↔IFCC；24h 尿蛋白定量与分层；Friedewald LDL-C；Katz 校正血钠；KDIGO CGA 风险；NaN/Inf 守卫）
- 中国参考区间表（WS/T 404 全系列 + 780、34 分析物 70 条、年龄 × 性别分层、别名归一化）
- 派生指标（有输入才算、缺项标缺、不硬算）
- 报告（汇总计数、空输入、JSON 结构与数值、文本关键行）
- 输入解析（竖线 / Tab / 逗号、缺列补空、注释与空行、BOM）
- Markdown 报告（表头、判定列、危急值/需核实小节、空输入）

## 目录结构

```
labguard/
├── moon.mod
├── labguard/            # 库包
│   ├── types.mbt        # 数据模型（RangeForm / Level / LabItem / CriticalHit …）
│   ├── range.mbt        # 参考范围与数值解析、格式化
│   ├── judge.mbt        # 判定
│   ├── units.mbt        # 单位归一化与换算
│   ├── critical.mbt     # 危急值规则表（42 条，带 source）与评估；名称匹配含「血清X」国标用词、比值守卫、标本排除
│   ├── calc.mbt         # 临床计算：CKD-EPI 2021 eGFR / 校正钙 / 阴离子间隙 / 渗透压
│   ├── interval.mbt     # 中国参考区间表（WS/T 404 / 780-2021）
│   ├── derived.mbt      # 派生指标自动识别（eGFR / 校正钙 / AG / 渗透压）
│   ├── report.mbt       # 批量分析、文本/JSON/Markdown 报告、国标补全
│   ├── bench_test.mbt   # @bench.T 性能基准（6 条核心路径）
│   ├── parse.mbt        # 输入文本解析
│   └── *_test.mbt       # 测试
├── cmd/main/            # CLI 入口
├── examples/            # 示例输入与期望输出
└── .github/workflows/   # CI：fmt / check / test（多后端）
```

## 设计取舍

- **不猜**：数值或参考范围解析失败时返回「无法判定」，单位不匹配时返回「需核实」，宁可不报也不误报。
- **可追溯**：每条判定都附带依据文本（区间本身、边界开闭），每条危急值都带 rule_id 与原因。
- **闭区间语义**：`3.5-5.5` 两端都算正常；`<5.0` 与 `<=5.0` 明确区分 5.0 本身是否正常。
- **名称匹配排除项**：`尿钾` 不按血钾规则、`糖化血红蛋白` 不按血红蛋白规则、`肌酐清除率` 不按肌酐规则。

## 来源与致谢

- 规则与换算系数参考国内常用「危急值报告制度」及公开检验医学资料整理；
- 逻辑与作者此前的临床查房小工具（`chafang-xiaoka`）中的检验参考值/危急值模块一致，本次以 MoonBit 重新实现为独立可复用的库与 CLI，并补齐了负数区间、开闭边界区分与测试；
- 项目骨架来自 `moon new` 官方模板。

## 许可证

[Apache-2.0](LICENSE)
