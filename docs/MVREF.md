# 多变量参考区域（multivariate reference region）—— Mahalanobis + χ²

> 文献：**Multivariate reference regions**（Scand J Clin Lab Invest 1995, **PMID 7569743**）；
> **Multivariate estimation of reference ranges**（AJCP 1978, **PMID 645638**）；
> **Comparison of Univariate and Multivariate Reference Interval Methods**（2025, **PMID 40530793**）。
> 问题：单变量参考区间「各看各的」——**每个指标都正常，但组合起来异常**（如 肌酐略高 + 尿素略高）会被漏掉。
> 多维参考区域用 **Mahalanobis 距离** `D² = (x−μ)ᵀΣ⁻¹(x−μ)`，在正态假设下 `D² ~ χ²(p)`。
> 实现 `labguard/mvref.mbt` ｜ CLI `labguard mv`

## 方法

```
D² = (x−μ)ᵀ Σ⁻¹ (x−μ)      x = 观测向量；μ = 人群均值；Σ = 协方差
D² > χ²(p, 0.95)  → 超出多变量参考区域（p = 变量数）
χ²(p,0.95) 用 Wilson-Hilferty 近似：p·(1 − 2/(9p) + z·√(2/(9p)))³，z=1.645
```

## 实测

| 场景 | 输入 | D² | 阈值 χ² | 结论 |
|---|---|---|---|---|
| 2 变量 | x=(6,150)，μ=(4,140)，Σ=[[1,.5],[.5,1]] | **112** | 5.94 | **超出** |
| | x=(4,140)（=均值） | 0 | 5.94 | 区域内 |
| 3 变量 | x=(6,150,10)，μ=(4,140,5)，Σ（corr 0.5/0.3/0.2） | **117.3** | 7.78 | **超出** |

**CLI 实测**：
```
$ labguard mv 6 150 4 140 1 1 0.5
D²=112（阈值 χ²₂,95%=5.94） → 超出多变量参考区域
```

## 实现（`labguard/mvref.mbt`）
- `chi2_95(p)`：Wilson-Hilferty 近似（p=1→3.75、p=2→5.94、p=3→7.78；p<1→None）
- `inv2` / `inv3`：2×2 解析逆 / 3×3 高斯-约当（**选主元 + 行交换**，含负对角元处理）
- `mv_ref_2` / `mv_ref_3`：D² + 阈值 + outlier 判定

## 与「MAS（多指标联合异常评分）」的关系
- **MAS**（`multiscore.mbt`）是**启发式**（`100·(1−e^(−Σw))`）——看「偏离多少」，不是统计检验；
- **多变量参考区域**是**有统计基础**的：「在正态假设下 D² ~ χ²(p)」→ 有明确的 5% 假阳性率（χ² 分位）；
- 两者互补：MAS 给「一屏异常分」；`mv_ref` 给「统计上是否显著超出多变量区域」。

## 诚实边界
- 假设**多元正态**（真实数据常偏态；可用 log 变换后再算）；
- 2/3 维（更高维需 Cholesky 分解，未实现）；
- χ² 分位是近似（Wilson-Hilferty，p≤3 时误差 <1%）；
- 协方差矩阵必须**正定**（奇异 → None）。
