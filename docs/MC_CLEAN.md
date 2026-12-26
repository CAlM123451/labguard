# 三线架构：通用（mc）× 清洗（clean）× 医疗（labguard）

> 仓库从一个「医疗检验库」扩展成**三层**（都在同一 module 里，各有测试/文档/CLI）：
>
> | 层 | 包 | 做什么 | 谁用 |
> |---|---|---|---|
> | **通用** | `mc/` | 概率/统计模拟引擎（PCG32 随机数、分布采样、蒙特卡洛、bootstrap、置换检验） | 任何人 |
> | **清洗** | `clean/` | CSV 健壮解析 + 缺失/离群检测 + 清洗报告 | 任何 CSV 数据 |
> | **医疗** | `labguard/` | 临床检验判定（40 规则 / 参考区间 / 10 算法 / 10 项 GPU 验证） | 临床/教学 |

## 一、通用层 `mc/` —— 概率/统计模拟引擎

| 能力 | API |
|---|---|
| 可复现随机数 | `Pcg32::new(seed, seq)` → `next_u32` / `next_f64` / `next_int` |
| 分布采样 | `sample_uniform` / `sample_normal`（Box-Muller）/ `sample_exponential` / `sample_poisson`（Knuth）/ `sample_binomial` / `sample_gamma_int` |
| CDF / 分位 | `normal_cdf`（A&S erf）/ `normal_ppf`（二分） |
| 蒙特卡洛 | `mc_pi`（π）/ `mc_integrate`（∫₀¹） |
| 重采样 | `bootstrap_means`（B 次均值）/ `quantile` / `permutation_test`（两样本置换） |

**为什么「通用」**：**纯统计计算**、不依赖医疗；**同种子同结果**（可复现）；**0 外部依赖**（除 core/math）。
**CLI 实测**：
```
$ labguard mc pi 200000      → 估计 π = 3.14
$ labguard mc int 200000     → ∫0^1 x² dx ≈ 0.33（理论 0.33）
$ labguard mc boot 500 1..10 → bootstrap 均值 95% CI = [4, 7.2]
```

## 二、清洗层 `clean/` —— CSV 数据清洗

| 能力 | API |
|---|---|
| **健壮 CSV 解析** | `parse_csv`（RFC 4180 引号转义 `""`、引号内逗号/换行、BOM 剥离、CRLF） |
| **缺失判定** | `is_missing`（空串 / `?` / `NA` / `N/A` / `null` / `nan` / `none`） |
| **列统计** | `column_stats` → n / missing / numeric / mean / sd / min / max / **outliers（\|z\|>3）** |
| **清洗报告** | `clean_report`（一页：行列数 + 每列缺失/数值/离群/均值/SD） |

**CLI 实测**：
```
$ labguard clean data.csv
数据清洗报告：行=5 列=2
  a	缺失=0	数值=5	离群(|z|>3)=0	均值=3	SD=1.581
  b	缺失=1	数值=0	离群(|z|>3)=0
```

## 二·b 数据校验（`clean/validate.mbt`）

| 规则 | 说明 |
|---|---|
| `Required(col)` | 该列不允许缺失（缺失 → 违反） |
| `Range(col, lo, hi)` | 数值 ∈ [lo, hi]；非数字也报 |
| `OneOf(col, [..])` | 取值 ∈ 枚举 |
| `Unique(col)` | 非缺失值必须唯一 |
| `NonNegative(col)` | 数值 ≥ 0 |

`validate(table, rules) -> Array[Violation]`（行号/列/规则/信息）；`validate_report` 人读报告（>20 条省略）。
缺列 → `missing_column`（行 0）。CLI：`labguard validate-csv <csv>`（示例规则）。
**实测**：含 `?`/负数/重复/非法枚举的 CSV 能逐条报出 —— 和 `clean_report`（描述性）互补。

## 三、医疗层 `labguard/`（原有，未动）

40 规则 / 34 分析物 70 条区间 / 10 个自研算法 / 10 项 GPU 验证 —— 见 `ALGORITHMS.md`。

## 四、三包测试与覆盖率（全 100%）

| 包 | 覆盖 | 测试 |
|---|---|---|
| `labguard` | 2043/2043 = 100% | 292 |
| `mc` | 134/134 = 100% | 20 |
| `clean` | 106/106 = 100% | 7 |
| **合计** | **2283/2283 = 100%** | **316**（4 后端全绿） |

## 五、写 mc / clean 时抓到的真 bug（已修）

| # | bug | 现象 | 修法 |
|---|---|---|---|
| 1 | **`next_f64` 的 53 位拼法错** | `(a*2^26 + b/2^27)/2^53` 最大到 **32**（不是 [0,1)）→ `sample_poisson` 的 `while p > l` 里 u 可 >1 → **死循环**（测试挂 9 分钟） | 改 `((a>>5)*2^26 + (b>>6))/2^53` ∈ [0,1) |
| 2 | **`normal_cdf` 忘了 x/√2** | Φ(1.96) 算成 **0.997**（应 0.975）→ `normal_ppf(0.975)` 也错 | `z = x/√2` 再 erf |
| 3 | `StringBuilder.write_string("")` 不清空 | `parse_csv` 的字段没被清 → 后续字段拼到前面 | 改 `field.reset()`（core 有 `reset()`） |

> 三个都是「写测试才抓到」——**没有测试这三行都能「跑」但结果是错的**（死循环 / Φ 错 / 解析错）。
