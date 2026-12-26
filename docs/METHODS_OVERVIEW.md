# 方法学总览（15 块）—— 一页看懂 labguard 做了什么

> 每条都带：**公式/方法 · 文献出处 · 代码 · CLI · 文档**。
> 覆盖「参考区间/阈值」方法学的完整主线 + 检验质量工具。

## 一、参考区间方法学（8 块）

| # | 方法 | 一句话 | 文献 | 代码 / CLI | 文档 |
|---|---|---|---|---|---|
| 1 | **LMS**（Cole 1992） | Box-Cox 偏态正态，修「均值±SD 算负下限」 | Cole 1992 Stat Med (PMID 1518992) | `lms.mbt` / `labguard lms` | `LMS_METHOD.md` · `LMS_CONTINUOUS.md` |
| 2 | **连续 LMS**（L(t)M(t)S(t)） | 年龄连续曲线（GAMLSS 形态，GPU） | Cole 1992；GAMLSS | `scripts/lms_continuous_gpu.py` | `LMS_CONTINUOUS.md` |
| 3 | **BPRI**（贝叶斯个体化） | 经验贝叶斯收缩 θ=(μ/τ²+nȳ/s²)/(1/τ²+n/s²) | Harris；Fraser | `scripts/bpri_gpu.py` | `RESEARCH_BPRI_AGE.md` |
| 4 | **间接法 refineR** | 从「健康+病理」混合数据拆出健康分布 | Ammer 2021 Sci Rep (PMID 34362961) | `scripts/indirect_refiner_gpu.py` | `INDIRECT_REFINER.md` |
| 5 | **样本量** | n=20 覆盖率仅 90.8~92.6% → n=120 才 95% | Wellek 2014 (PMID 25029084) | `scripts/sample_size_gpu.py` | `SAMPLE_SIZE.md` |
| 6 | **置信区间**（二项秩法） | n=120, p=2.5% → 秩区间 [1,7] | CLSI EP28-A3c；PMID 12867273 | `refci.mbt` / `labguard refci` | `REF_CI.md` |
| 7 | **转应用验证** | CLSI 20 人规则（e≤2 接受 / 3-4 再测 / >4 拒绝）+ 接受概率 | CLSI EP28-A3c；PMID 29017389 | `transference.mbt` / `labguard trans` | `TRANSFERENCE.md` |
| 8 | **不确定度 RCV** | RCV_u = √2·Z·√(CVi²+CVa²+u²)（u 加进来 → +43%） | Rigo-Bonnin 2020 (PMID 32243886) | `rcv_uncert.mbt` / `labguard rcv-u` | `RCV_UNCERTAINTY.md` |

## 二、阈值与判定方法学（5 块）

| # | 方法 | 一句话 | 文献 | 代码 / CLI | 文档 |
|---|---|---|---|---|---|
| 9 | **CDL vs RI** | 「异常」≠「得病」：RI 异常 19.54% vs CDL 9.65% | IFCC 2018 (PMID 30047297) | `cdl.mbt` / `labguard cdl` | `CDL_VS_RI.md` · `CDL_API.md` |
| 10 | **多变量参考区域** | Mahalanobis D² + χ²(p,0.95)（2/3 变量） | Scand J Clin Lab Invest 1995 (PMID 7569743) | `mvref.mbt` / `labguard mv` | `MVREF.md` |
| 11 | **多重检验** | 1−0.95^k：查 10 项 → 40.1% 至少 1 项异常；BH-FDR | Benjamini & Hochberg 1995 | `multipletests.mbt` / `labguard mtest` | `MULTIPLE_TESTING.md` |
| 12 | **阈值评价** | Youden J + DCA 净获益 NB | Vickers 2006 (PMID 17099194) | `threshold_eval.mbt` / `labguard youden` `dca` | `THRESHOLD_EVAL.md` |
| 13 | **分位数估计** | Harrell-Davis（全次序统计量加权）vs 次序统计量 | Harrell & Davis 1982；PMID 31944263 | `hd.mbt` / `labguard hd` | `HARRELL_DAVIS.md` · `HD_VS_ORDER.md` |

## 三、检验质量与管理（2 块）

| # | 方法 | 一句话 | 文献 | 代码 / CLI | 文档 |
|---|---|---|---|---|---|
| 14 | **个体性指数 II** | II=CVi/CVg：<0.6 群体区间可用；>1.4 需个体化 | Harris 1974；PMID 34644816 | `individuality.mbt` / `labguard ii` | `II.md` |
| 15 | **六西格玛 Σ + Bland-Altman** | Σ=(TEa−|bias|)/CV（+质控规则）；BA 一致性 + ICC | Westgard 2023；Bland & Altman 1986 | `sigma.mbt` · `bland_altman.mbt` / `labguard sigma` `ba` | `QUALITY_TOOLS.md` |

## 四、三线架构

| 层 | 包 | 内容 | 覆盖 |
|---|---|---|---|
| **医疗** | `labguard/` | 40 规则 / 34 分析物 70 条区间 / 10 自研算法 / 15 块方法学 | 2472/2472 |
| **通用** | `mc/` | PCG32 / 6 分布 / 蒙特卡洛 / bootstrap / 置换 | 134/134 |
| **清洗** | `clean/` | CSV 解析 / 缺失 / 稳健离群 / 插补 / 校验 | 329/329 |

> 三包合计 **2935/2935 = 100%**（`moon coverage`）；**390 测试 × 4 后端**。
