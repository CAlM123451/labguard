# 连续结果显著性：RCV / Δ差异检查（DELTA）

> 临床检验的「Δ 差异检查（delta check）」：同一个人**这次与上次**的结果相比，
> 变化是「真的变了」还是「生理波动 + 分析误差」？用 **RCV（参考变化值）** 回答。

## 公式（Harris & Yasaka；Fraser）

```
RCV(%) = √2 × Z × √(CVa² + CVi²)
```

- `CVa`：**分析变异**（本实验室质控数据，%）。本库 CLI 默认 2.0%，可用 `--cva` 指定本院值；
- `CVi`：**个体内生物变异**（%，EFLM/Westgard 生物变异数据库的文献近似值，见下表）；
- `Z`：双侧 95% → 1.96；单侧 95% → 1.65（`--z` 可改）；
- 变化 % = (本次 − 上次) / 上次 × 100；|变化| > RCV → 显著（值得关注），否则在生理波动+分析误差内。

依据：**Harris EK, Yasaka T. On the calculation of a "reference change" for comparing two consecutive measurements. Clin Chem. 1983;29(1):25-30**；Fraser, *Reference change values*（PubMed 21958344）；
Lex et al. *Biochem Med* 2019;29(2):020502；EFLM 生物变异数据库。

## 内置 CVi（文献常见近似值，%）

| 项目 | CVi | 项目 | CVi |
|---|---|---|---|
| 血钾 | 4.8 | 葡萄糖 | 6.0 |
| 血钠 | 1.0 | 血钙 | 2.3 |
| 血氯 | 1.5 | 尿素 | 12.3 |
| 肌酐 | 5.9 | 尿酸 | 8.6 |
| 血红蛋白 | 2.7 | 白细胞 | 11.1 |
| 血小板 | 9.6 | ALT | 15.3 |
| AST | 12.0 | 乳酸 | 8.0 |
| 总胆红素 | 19.3 | 白蛋白 | 2.6 |

> 这些是**文献近似值**（不同人群/方法略有差异）；正式使用应以本院/EQA 数据为准。
> 未收录的项目 `cvi_of` 返回 `None`（不猜）。

## 用法

```bash
# CLI：血钾 4.0 → 4.5（+12.5%）vs RCV 14.41% → 不显著
moon run cmd/main -- delta 血钾 4.0 4.5
#   RCV = 14.41%（Z=1.96，CVa=2%，CVi=4.8%）
#   不显著：|变化| ≤ RCV → 在生理波动 + 分析误差范围内

# 肌酐 80 → 100（+25%）vs RCV 17.27% → 显著
moon run cmd/main -- delta 肌酐 80 100
#   显著：|变化| > RCV → 值得关注
```

库 API：

```moonbit
@labguard.rcv_percent(cva=1.0, cvi=4.8, z=1.96)        // ≈ 13.59%
@labguard.delta_check(previous=4.0, current=4.5, cva=1.0, cvi=4.8, z=1.96)
@labguard.cvi_of("血钾")                                  // Some(4.8)
```

## 为什么这是「技术攻关」

- **不是简单比大小**：要同时建模**分析变异**与**个体内生物变异**，用 √2 反映「两次测量」的方差叠加，
  用 Z 控制假阳性（1.96 → 双侧 95%）；
- **和「参考区间」互补**：参考区间回答「这次是否正常」，RCV 回答「这次和上次比是否真的变了」——
  两者是临床检验的两个正交问题；
- **可追溯**：公式 + CVi 来源写在文档；CVa 由本院填（不硬编造一个「权威值」）；
- **有边界**：CVi 未收录 → `None`；previous/current ≤ 0 → `None`；不猜。

## 与「参考区间」的分工

| 问题 | 工具 |
|---|---|
| 这次结果正常吗？ | 参考区间（`judge_item` / `lookup_interval`） |
| 这次和上次比，变了吗？ | **RCV / `delta_check`** |
| 是否危及生命？ | 危急值规则（`assess_critical`） |

> 注：RCV 假设稳态、两值可比（同方法/同实验室）、数值近似正态；Δ 检查在临床实验室也用于**自动审核**。

## 进阶：贝叶斯概率 / 误差传播 / CVi 敏感性

### 1) 贝叶斯 RCV 概率（`bayesian_rcv_probability`）

不止「超没超阈值」，还给一个**尾部概率**：`P(|变化| ≥ 观测值 | 稳态)`。
- 变化 20%（CVa 1%、CVi 4.8%）→ 尾部概率 **0.65%**（很小 → 变化「很显著」）；
- 变化 0 → 概率 **100%**（无变化最可能）；
- 变化 13.59% ≈ RCV → 概率 ≈ **5%**（与 Z=1.96 双侧 95% 一致——自洽）。
- CLI：`labguard delta 血钾 4.0 4.8 --prob`。

实现用 Abramowitz-Stegun 的 `erf` 近似（误差 <1.5e-7，无需外部数学库）。

### 2) 误差传播（组合指标的不确定度）

`anion_gap_with_uncertainty(na, cl, hco3, u_na, u_cl, u_hco3)`
→ `(AG, u_AG)`，`u_AG = √(u_Na² + u_Cl² + u_HCO3²)`（偏导 ±1）；
`osmolarity_with_uncertainty(na, glu, urea, ...)` → `u = √((2u_Na)² + u_Glu² + u_Urea²)`。
用途：报告 AG=16±0.77、渗透压=290.5±1.0 —— **给出不确定度**，而不是一个光秃秃的数字。

### 3) CVi 敏感性（`rcv_sensitivity`）

`rcv_sensitivity(cva, [cvi...], z)` → `[(cvi, rcv)...]`：CVi 从 2% 到 8% 时 RCV 怎么变
（单调递增）。回答「**CVi 估计不准会怎样**」——敏感性分析。
