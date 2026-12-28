# labguard v0.11.0 发布说明

> 2026-12-28 ｜ `moon add CAlM123451/labguard@0.11.0` ｜ 上一版：[v0.9.0](https://github.com/CAlM123451/labguard/blob/main/docs/RELEASE_NOTES_0.9.0.md)

从 v0.9.0 到现在，除了 40 条危急值规则 / 34 分析物参考区间这些「主体」，
补上了**一个通用的概率统计模拟包（`mc`）＋ 一个数据清洗校验包（`clean`）＋ 15 块方法学**，
并把**在线 demo 重做了一版**（深色主题、CPS 概率条、双栏布局、移动端适配）。

---

## 一、新增能力（按「能用来干什么」分）

### 1. 危急值临近评分 CPS —— 本库原创的组合模型

`proximity_assess(value, threshold, cva, cvi, k)`

- 用 **RCV 步距（RD）** 回答「离阈值还有几个波动步」；
- 用 **k 次复查越线概率** 回答「再复查两次会不会越线」：`P = 1 − (1 − Φ̄(RD))^k`；
- 分级 **A / B / C / D**，阈值经 **1000 万次蒙特卡洛**校准（[docs/CPS_CALIBRATION.md](https://github.com/CAlM123451/labguard/blob/main/docs/CPS_CALIBRATION.md)）。

> 修正记录：旧版曾用「连续监测反射原理 2·Φ̄(RD/√k)」，比「k 次离散复查」高一倍；
> 用 1e7 次模拟证伪后改为独立模型（[docs/CPS_REAL_WORLD.md](https://github.com/CAlM123451/labguard/blob/main/docs/CPS_REAL_WORLD.md) 又验证了真实人群的告警率）。

### 2. 个体化与趋势

| 模块 | 作用 |
|---|---|
| `PRI`（`personalized_interval`） | 个体化参考区间：用既往结果估「这个人的 set point」 |
| `TrendScore` | 趋势评分（阈值 **≥95** 经 GPU 校准；旧阈值 60 假阳性 31.88% 被证伪） |
| `LMS` / `LMS 连续` | Cole 1992 偏态正态 LMS 曲线；`L(t)M(t)S(t)` 随年龄变化 |
| `BPRI` | 经验贝叶斯收缩（小样本个体的区间） |
| `DistributionFit` | 偏度/峰度/JB 检验 → 该用参数法还是非参数法 |
| `HD`（Harrell-Davis 分位） | 小样本分位估计；带对比实验 `HD_VS_ORDER.md`（**小样本下反而更差**，诚实记录） |
| `MAS`（多指标联合评分） | `MAS = 100·(1 − e^(−Σw))`，危急 ×1.5 |

### 3. 参考区间的方法学工具（评审/实验室常用）

`ref_limit_ci`（二项秩法置信区间）· `transference_verdict`（CLSI EP28-A3c 20 人规则）·
`accept_probability` · `sample_size` 实验（n≥120）· `indirect_refiner`（间接法）·
`rcv_uncertainty`（不确定度对 RCV 的抬升：u=5% → RCV +43%）· `MVREF`（多变量参考区域 + χ²）·
`multipletests`（1−0.95^k / Bonferroni / BH-FDR）· `threshold_eval`（Youden / DCA 净获益）·
`individuality`（II = CVi/CVg）· `sigma`（六西格玛 Σ）· `bland_altman` + `icc_approx`

### 4. 两个通用子包（同一 module 里，`moon add` 同一行）

- **`mc`**：纯 MoonBit 的 PCG32 + 分布采样（正态/指数/泊松/二项/gamma）+ `normal_cdf` / `normal_ppf` +
  `mc_pi` / `mc_integrate` / `bootstrap_means` / `quantile` / `permutation_test`；
- **`clean`**：RFC 4180 CSV 解析（BOM、`reset()`）+ `validate`（Required/Range/OneOf/Unique/NonNegative）+
  `robust_outliers`（MAD-z / Tukey）+ `impute`（median/mean/linear/多重插补 Rubin 合并）。

### 5. 工程侧

- **在线 demo 重做**：深色主题 + 4 张统计卡 + 分类告警区 + CPS 概率条 + 双栏 + Ctrl+Enter + 移动端折叠列
  → https://calm123451.github.io/labguard/demo/
- **LLM 友好的输入**：`parse_hl7_oru`（HL7 v2 ORU）/ `parse_csv_export` / `loinc_to_name`（43 码）——接 LIS 数据
- **CLI 24 个子命令**：`check` / `audit` / `diff` / `mas` / `distfit` / `pri` / `trend` / `import` /
  `validate-csv` / `cooccur` / `lms` / `refci` / `trans` / `rcv-u` / `hd` / `cdl` / `mv` / `mtest` /
  `youden` / `dca` / `ii` / `sigma` / `ba` / `robust` / `impute` / `clean` / `mc`

---

## 二、验证（可复现，脚本在 `scripts/`）

| 项 | 结果 |
|---|---|
| 测试 | **396 × 4 后端**（wasm / wasm-gc / js / native）全绿 |
| 覆盖率 | **100%**（2983/2983，`moon coverage`） |
| 独立对拍 | 1000 组 **0 差异**（`python scripts/cross_check.py 1000`） |
| **JS 接口模糊测试** | **33,074 次 → 0 失败**（`node scripts/fuzz_js_api.mjs`；抓到并修了 2 个 JSON 转义 bug） |
| **CLI ↔ JS 端到端对拍** | 1,000 行 / **2,456 条全一致**（`python scripts/cross_check_js.py 1000`） |
| 1000 万次蒙特卡洛 | RCV 假阳性率最大偏差 **0.023pp** |
| 真实数据 | NHANES 26,673 人 × 17 分析物 → 419,378 条 → 危急值 **0.088%** |
| **真实人群 CPS** | NHANES 5,896 人 → 危急值 0.47% / 临近 **1.81%**（90% 来自血钾） |
| 阈值网格 | 14 规则 × 阈值 → 命中率差 **10~100 倍**（钾 3.0→0.16% vs 3.5→4.71%） |
| LOINC | 34/34 通过；修了 **5 个错码**（如 β2MG 1959-6→83078-6） |
| 文献 | 30 规则 → PubMed 25 篇入选；参考区间 12 篇；RCV 原始文献 PMID 6848276 |
| 修过的 bug | **27 条**（[docs/BUGS_FOUND.md](https://github.com/CAlM123451/labguard/blob/main/docs/BUGS_FOUND.md)，含 CPS 公式、TrendScore 阈值证伪、子串误匹配 6 处…） |

**证据汇总**：[docs/EVIDENCE.md](https://github.com/CAlM123451/labguard/blob/main/docs/EVIDENCE.md)（13 条，每条都给了「结论 + 复现命令 + 结果文件」）

---

## 三、怎么用

```bash
# 命令行
moon add CAlM123451/labguard@0.11.0

# 库
import "CAlM123451/labguard/labguard"
# 通用统计模拟 / 数据清洗
import "CAlM123451/labguard/mc"
import "CAlM123451/labguard/clean"
```

```bash
# 一次检查（40 条规则 + 参考区间 + 危急值）
labguard check examples/sample.txt --age 30 --sex M --ref

# 危急值临近
labguard proximity 5.5 6.0 --cvi 4.8 --cva 1.0 --k 1

# 复核：仪器判定 vs 国标判定
labguard audit examples/sample_audit.txt --age 30 --sex M
```

---

## 四、局限（写在前面）

- **危急值阈值国内无统一标准** → 每条规则带 `source`，**以本院经医务科批准为准**；
- 参考区间需按 **WS/T 402** 验证后使用（`labguard validate`）；
- **CPS / RCV 是预警辅助指标，不是诊断**，不能替代医院危急值报告流程；
- 敏感度/样本量等为**方法学工具**，参数（CVi/CVa/TEa）要按本实验室实测填；
- 本库**不替代 LIS**，只做「规则 / 复核 / 特殊人群 / 变化 / 预警」这一层。

---

## 五、文档入口

- 第一次看 → [docs/INDEX.md](https://github.com/CAlM123451/labguard/blob/main/docs/INDEX.md)（按评审维度 01–04 的阅读路径）
- 方法学总览 → [docs/METHODS_OVERVIEW.md](https://github.com/CAlM123451/labguard/blob/main/docs/METHODS_OVERVIEW.md)（15 块方法学一页放完）
- 证据 → [docs/EVIDENCE.md](https://github.com/CAlM123451/labguard/blob/main/docs/EVIDENCE.md) ｜ 修过的 bug → [docs/BUGS_FOUND.md](https://github.com/CAlM123451/labguard/blob/main/docs/BUGS_FOUND.md)
- 在线试 → https://calm123451.github.io/labguard/demo/
