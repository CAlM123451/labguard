# 自研算法总览（5 个算法 + 3 次 GPU 校准）

> 这不是「调库」——这些算法是 labguard 自己设计的（模型/假设/边界/验证都写清），
> 并用 **4090 GPU** 做大规模模拟校准阈值。**一页看全**。

## 一、5 个算法（按顺序）

| # | 算法 | 一句话 | 输入 → 输出 | 代码 |
|---|---|---|---|---|
| 1 | **CPS** 危急值临近评分 | 离阈值还差几个「波动步」+ k 次复查越线概率 | 值、阈值、CVa/CVi、k → RD/分级/概率 | `proximity.mbt` |
| 2 | **PRI** 个体化参考区间 | 跟「这个人自己」比，而非人群 | 历史值 → 均值±Z·√(CVi²+CVa²)·均值 | `personal.mbt` |
| 3 | **TrendScore** 趋势评分 | 连续 N 次是否「持续单向变化」0~100 | 序列 → 分数（Mann-Kendall + 幅度） | `personal.mbt` |
| 4 | **DistributionFit** 分布拟合 | 该用哪种参考区间方法（参数/对数正态/非参数） | 样本 → 偏度/峰度/JB → 方法 | `distfit.mbt` |
| 5 | **MAS** 多指标联合异常评分 | 一屏的异常合成 0~100 | 报告 → score + 贡献项 | `multiscore.mbt` |

### 1) CPS（Critical Proximity Score）
```
波动尺度 s = value·√(CVa²+CVi²)/100;  RD = |T−value|/s
P_cross(k) = 1 − (1 − Φ̄(RD))^k     （k 次独立复查的越线概率）
分级：A(RD<1) / B(<2) / C(<4) / D(≥4)
```
- 例：5.9→6.0：RD=0.35（A），k=1 越线 **36.48%**；5.5→6.0：RD=1.85（B），k=1 **3.19%**
- 文献依据：RCV（Harris & Yasaka 1983）+ 独立复查模型（`cps_validate.py` 验证）
- **已接入 `check` 报告**（text/JSON/MD 自动输出 proximities，只报 A/B 级）

### 2) PRI（Personalized Reference Interval）
```
set point = 历史均值（或 EWMA）
PRI = set point ± Z·√(CVi² + CVa²)·set point
```
- 例：血钾历史 4.0/4.1/4.2/4.1/4.0 → **PRI [3.69, 4.47]**；当前 4.6（群体 3.5-5.3 内「正常」）→ **PRI 判「高」**
- 依据：Harris 1974 / Fraser（CVi ≪ CVg → 个体化区间更窄、更敏感）

### 3) TrendScore（趋势评分 0~100）
```
M = |S|/(n(n−1)/2)（Mann-Kendall 单调性）； A = min(1, |Δ%|/(Z·√(CVi²+CVa²)))
score = 100·(0.5·M + 0.5·A)
```
- 例：`4.0 4.2 4.4 4.6` → **100**；`4.0 4.1 4.0 4.1`（锯齿）→ **29.67**；缓降 `4.0 3.98 3.96 3.94` → **57.8**

### 4) DistributionFit（分布拟合）
```
偏度 g1、峰度 g2 → JB = n/6·(g1²+g2²/4)（临界 5.99 @α=0.05）
JB<5.99 → parametric ｜ g1>0.5 且 ln(x) 过 → lognormal ｜ 否则 nonparametric
```
- 近正态样本（n=20）→ JB 0.62 → parametric；正偏样本 → JB 8.54、ln 后 1.88 → lognormal

### 5) MAS（Multi-analyte Abnormality Score）
```
z = 越界相对量； w = min(z,1)（危急值 ×1.5）； MAS = 100·(1 − e^(−Σw))
```
- 样例（6 异常 / 4 危急）→ **99.15**（血糖 z=4.05、肌酐 z=6.66…）；仅血钾 6.8 → 29.85；全正常 → 0

## 二、3 次 GPU 校准（4090 · cupy-cuda12x）

| # | 校准对象 | 规模 | 结论 | 档位含义 |
|---|---|---|---|---|
| 1 | **TrendScore 阈值** | 2000 万次 × 5 情形 | ⚠️ **≥60 假阳性 31.88%** → 改看 **P95=94.7**（≥95 ≈5%） | 稳态 P95 94.7；对小漂移不敏感 |
| 2 | **CPS 的 A/B/C/D** | 1000 万次 × 8 RD × 4 k | ✅ 公式与模拟吻合 **<0.02pp** | **A 15.9~50% / B 2.3~15.9% / C 0.003~2.3% / D <0.003%**（k=1 越线概率） |
| 3 | **MAS 分界** | NHANES 26,673 人 × 17 分析物 | 分布：中位 17.4 / **P95 75.5** / P99 91.5 | **≥70 ≈ 前 7.6%、≥90 ≈ 前 1.2%** |

## 三、算法们的关系（分工）

```
单值：judge（低/正常/高）→ assess_critical（危急值）→ CPS（离阈值几步/越线概率）
连续：delta_check（RCV）→ TrendScore（多次趋势）→ PRI（个体化区间）
整体：MAS（一屏联合异常）→ DistributionFit（这批数据该用哪种方法）
```
- **RCV**：这次 vs 上次变化显著吗？ ｜ **CPS**：离阈值几步？
- **PRI**：相对他自己异常吗？ ｜ **TrendScore**：多次是否持续单向？
- **MAS**：一屏整体有多异常？ ｜ **DistributionFit**：参考区间该用哪种算法？

## 四、诚实边界（都写在各文档）

- 5 个算法都是**启发式/统计辅助**，**不是临床评分**，需人工复核；不替代诊断；
- **趋势阈值**被 GPU 校准证伪（≥60 → 改 ≥95）；
- **大样本 JB 过度敏感**（NHANES 17 分析物全判 nonparametric → 应看偏度/峰度）；
- 每个算法的期望值都用 **Python 独立复算**，292 测试锁住；覆盖率 100%。

> 相关文档：`CPS.md` `PRI_TREND.md` `DISTFIT.md` `TREND_CALIBRATION.md` `CPS_CALIBRATION.md` `MAS_CALIBRATION.md`
