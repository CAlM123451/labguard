# 清洗包 v2：稳健异常值检测（MAD/Tukey）+ 缺失值插补（含多重插补）

> 上一版 `clean/` 只有「CSV 解析 + 缺失计数 + 均值/SD 离群(|z|>3) + 校验规则」。
> 这轮补「清洗的第二阶段」：**稳健异常值**（不被极端值拉歪）与 **缺失插补**（含 Rubin 合并的多重插补）。
> 文献：van Buuren et al (2011) *Int J Methods Psychiatr Res* **PMID 21499542**（MICE）；Iglewicz & Hoaglin（MAD-z）；Tukey 栅栏。

## 一、稳健异常值（`clean/robust.mbt`）

| 方法 | 公式 | 优点 |
|---|---|---|
| **MAD 修正 z** | `z = 0.6745·(x−median)/MAD`，\|z\|>3.5 → 异常 | 不依赖均值/SD → 不被极端值拉歪 |
| **Tukey 栅栏** | `Q1−1.5·IQR` / `Q3+1.5·IQR`（轻度）；`3·IQR`（极端） | 分布无关；给出「轻度/极端」分级 |

**CLI 实测**（1..9 + 1000）：
```
$ labguard robust --file data.csv
中位=5 MAD=2 Q1=2.5 Q3=7.5 IQR=5；MAD-z>3.5 判异常 1 个；Tukey 轻度 1 个 / 极端 1 个
```
→ 与上一版「|z|>3（均值±SD）」比：**1000 这样的极端值会把均值/SD 拉歪（前面 NHANES 的 1..10+1000 例子中 z 才 3.0，差点漏判）**；MAD-z「中位=5、MAD=2 → 1000 的 z≈168」→ 稳稳抓住。

## 二、缺失值插补（`clean/impute.mbt`）

| 方法 | 说明 |
|---|---|
| `impute_median` | 缺失用观测中位数填（偶数取平均） |
| `impute_mean` | 缺失用观测均值填 |
| `impute_linear` | 中间线性插值；两端前向/后向填充 |
| `multiple_impute(xs, m, seed)` | **多重插补**（MICE 简化）：m 次随机插补 → **Rubin 规则**合并（mean / total_sd / within_var / between_var） |

**CLI 实测**（含 1 个空）：
```
$ labguard impute --file data.csv
中位插补完成：共 5 个，填补缺失 1 个
```

## 与「上一版 clean」的关系
- 上一版：`column_stats` 的 `outliers` = 「|z|>3」（均值±SD）→ **对极端值敏感**；
- 新版：**MAD-z + Tukey** 是「稳健」的——**不依赖均值/SD**；
- 插补：补上「有缺失时怎么办」（中位/均值/线性/多重插补）。

## 诚实边界
- 多重插补是**简化 MICE**（从观测分布随机抽，不是回归预测）→ 只演示「Rubin 合并」的框架；
- lcg （线性同余）随机数只用于可复现；
- MAD = 0（多数值相同）时跳过 MAD-z（避免除零），只用 Tukey。
