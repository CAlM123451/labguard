# 新算法：异常共现贝叶斯（Co-occurrence Bayes）

> 看到「某个指标异常」时，**还该关注哪些指标**？——用 NHANES 26,673 人学出来的条件概率。
> 代码 `labguard/cooccur.mbt` ｜ 脚本 `scripts/cooccurrence_bayes.py` ｜ 数据 `docs/cooccurrence_bayes.json`

## 方法

对 17 个分析物（WS/T 404 区间判「异常」），算：
```
P(B 异常 | A 异常) = P(A∧B) / P(A)      （置信度）
lift = P(B|A) / P(B)                     （>1 正相关）
```
输入：已知异常列表 → 输出：**按 lift 降序的「建议关注」**（只收 lift ≥ min_lift，去重、不含已知项）。

## 实测（NHANES 2011-2018，26,673 人 × 17 分析物）

| 已知异常 A | 建议看 B | P(B|A) | lift |
|---|---|---|---|
| **ALT** | **AST** | **58.81%** | **6.22** |
| **血清钠** | **血清氯** | 30.58% | 4.86 |
| **总蛋白** | **白蛋白** | 54.05% | 3.22 |
| ALT | GGT | 38.31% | 2.89 |
| 磷 | ALP | 41.03% | 2.72 |
| 血清钾 | 血清氯 | 14.16% | 2.25 |
| AST | GGT | 29.47% | 2.22 |
| 总钙 | 磷 | 20.76% | 1.99 |

**读法**：
- **ALT 异常 → 58.81% 会 AST 异常**（lift 6.22）——肝细胞损伤的「同升」有数据支撑；
- **钠 ↔ 氯**（4.86）、**总蛋白 ↔ 白蛋白**（3.22）、**磷 ↔ ALP**（2.72）——生理关联被数据复现；
- 这不是「因果」，是「**共现**」——提示「该顺便看一眼」而不是「一定是」。

## API / CLI

```moonbit
@labguard.cooccur_suggest(["ALT"], top_n=5, min_lift=2.0)   // → [ {a:"ALT", b:"AST", p:58.81, lift:6.22}, ... ]
@labguard.cooccur_text(abnormal, rows)                      // 人读文本
```
```bash
$ labguard cooccur ALT
已知异常 1 项 → 建议关注 2 项：
  ALT 异常 → 建议看 AST（P(AST异常|ALT异常)=58.81%，lift=6.22）
  ALT 异常 → 建议看 GGT（P(GGT异常|ALT异常)=38.31%，lift=2.89）
```

## 诚实边界
- **共现 ≠ 因果**；lift 高只说明「同时出现」，不说明「A 导致 B」；
- 数据是 NHANES（普通人群），**不是临床队列** → 结论是「人群共现」；
- 表里只收 **lift ≥ 2** 的强关联（17 分析物里 16 条）；弱关联（lift<2）已过滤。

## GPU 验证（4090）

- **`scripts/cooccurrence_bayes_gpu.py`**（cupy）：`A^T·A` 一次算 17×17 共现矩阵 → 结果与 CPU 版**完全一致**（ALT→AST 58.81、lift 6.22）。
- **`scripts/cooccur_permutation_gpu.py`**（cupy，**10000 次置换**）：对每列独立打乱（保持边缘分布）→ 得到 P(B|A) 的 null 分布 →
  **14 对强关联（lift≥2）全部显著（p = 0.0001 = 1/10001 下限，0/10000 次更极端）**。
  → 共现不是偶然（随机打乱后没有任何一次能达到真实的共现强度）。

> 结果：`docs/cooccurrence_bayes_gpu.json`、`docs/cooccur_permutation_gpu.json`
