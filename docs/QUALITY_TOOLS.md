# 检验质量工具：六西格玛 Σ + Bland-Altman 一致性

> 文献：**Westgard Six Sigma**（Crit Rev Clin Lab Sci 2023 **PMID 35978530**）；
> **Bland & Altman (1986) *Lancet* PMID 2868172**。
> 这两个是「检验科方法学评价」的经典工具——补上 labguard「质量管理」这一维。

## 一、六西格玛 Sigma（`labguard/sigma.mbt`）

```
Σ = (TEa − |bias|) / CV       （TEa=允许总误差%，bias=偏倚%，CV=不精密度%）
```
**判读**（Westgard）：≥6 世界级 / 5-6 优秀 / 4-5 良好 / 3-4 临界 / <3 差。

**质控规则推荐**（`sigma_qc_rule`）：
| Σ | 规则 |
|---|---|
| ≥6 | 1_3s（单规则，最简） |
| 5–6 | 1_3s + 2_2s |
| 4–5 | 多规则（1_3s/2_2s/R_4s/4_1s） |
| 3–4 | 多规则 + 更严（或改进方法） |
| <3 | 不可接受：需改进方法 |

**CLI 实测**：
```
$ labguard sigma 7.5 2.0 1.5
Σ = (TEa−|bias|)/CV = (7.5−2)/1.5 = 3.67 → 临界
  推荐质控规则：多规则 + 更严（或改进方法）
```

## 二、Bland-Altman 一致性（`labguard/bland_altman.mbt`）

```
d = A − B；bias = mean(d)；LoA = bias ± 1.96·SD(d)；一致比例 = |d| 在 LoA 内比例
```
**CLI 实测**（a=1..5，b=1.1,2.1,2.9,4.2,4.8）：
```
$ labguard ba 1,2,3,4,5 1.1,2.1,2.9,4.2,4.8
n=5 bias=-0.02 SD(d)=0.16 LoA=[-0.34, 0.3] 在LoA内=100%
  ICC(近似) = 0.99
```
→ 两法「平均差 -0.02、LoA [-0.34, 0.30]、100% 落在 LoA 内」→ **一致性很好**。

## 与 labguard 的关系
- 之前 labguard 的「验证」是「**对拍**（和独立实现对比）」；Sigma/BA 是「**方法学评价**」：
  - Sigma：「这个项目够不够好（TEa/bias/CV）」；
  - BA：「两种方法/两台仪器一致吗」；
- 它们与 `EVIDENCE.md` 的「验证闭环」互补——**验证的「统计」面**。

## 诚实边界
- Sigma 需要 TEa（允许总误差，来自室间质评/CLIA/WS/T 等）——**不是自动给的**；
- Bland-Altman 的 LoA 假设差值是「近似正态 + 方差齐」；
- `icc_approx` 是简化版 ICC（不是方差分析版的 ICC(1,1)）——**只用来看「粗量级的一致性」**。
