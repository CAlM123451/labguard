# 参考限的 90% 置信区间（二项秩法）—— CLSI EP28-A3c 要求报告

> 文献：**「Reference intervals: an update」PMID 12867273 (Clin Chim Acta 2003)**；
> **CLSI EP28-A3c** 要求「报告参考限的 90% 置信区间」——
> 这正是「**n≥120**」规定的由来：n 太小，参考限的秩区间太宽（不确定度大）。
> 实现 `labguard/refci.mbt` ｜ CLI `labguard refci --file` ｜ 测试 `labguard/refci_test.mbt`

## 方法（非参数，基于二项分布）

```
第 p 百分位用「排序后第 r 个观测」估计；它的 95% CI 是「第 r_low 到 r_high 个次序统计量」，
其中 r_low/r_high 由二项分布 B(n, p) 的累积概率 ≥ 1−α 决定：
  P(r_low−1 ≤ Bin(n,p) ≤ r_high−1) ≥ 1−α
秩区间 [r_low, r_high] 就是参考限的置信区间。
```

## 实测（MoonBit 实现 vs Python 精确二项 对拍）

| n | p | 秩区间 | 覆盖概率 | 含义 |
|---|---|---|---|---|
| **120** | 0.025 | **[1, 7]** | 96.8% | ✅ 95% CI 存在（n=120 刚够） |
| 400 | 0.025 | **[6, 18]** | 95.9% | 更窄 |
| 20 | 0.025 | **不存在** → None | — | **n=20 连 95% CI 都给不出** |
| 29 | 0.975 | [28, 29] | 96.4% | 上侧（p 接近 1） |

**CLI 实测**（n=29 的 demo 数据）：
```
$ labguard refci --file data.csv
n=29（排序后）
  p=0.03 → 样本不足，95% 秩区间不存在
  p=0.98  p=0.975 n=29 → 秩区间 [28, 29] = [200, 260]（覆盖 96.36%）
```

## 发现的 bug（已修）

- **`r_high` 可能 = n+1（越界）**：p 接近 1 时 `best_u` 可以 = n → `r_high = best_u+1 = n+1` → 索引 `sorted[n]` 越界（wasm RuntimeError）。
  → **钳到 n**（`if best_u + 1 > n { n } else { best_u + 1 }`）。
- 另：**n=20、p=0.025 时秩区间不存在**（循环 `1..=k0` 未执行 → `best_prob=0` 却返回 Some）→ 加「`best_prob < target → None`」检查。

## 与「样本量实验（SAMPLE_SIZE.md）」的关系

- 上一轮（GPU 抽样）说的是「**估计的 SD 随 n 变小**」；这一轮（二项秩法）说的是「**95% 置信区间的宽度**」；
- **两者一致**：n=20 时 CI 都「给不出/很宽」，n=120 时能给出合理 CI → 支持 CLSI 的 n≥120；
- 数学上：二项秩区间宽度 ≈ 2·z·√(p(1−p)/n) → **n=120 时 2.5% 分位的 95% CI 约 ±4 个秩**（[1,7] 宽 6）。

## 可复现
```bash
labguard refci --file data.csv     # 2.5% / 97.5% 的 95% 置信区间（二项秩法）
```
