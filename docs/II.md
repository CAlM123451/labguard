# 个体性指数（Index of Individuality, II）—— 群体参考区间对个体监测有用吗？

> 文献：**Harris EK (1974)**「Effects of intra- and inter-individual variation on the appropriate use of normal ranges」*Clin Chem*；
> **PMID 34644816**（GDF-15 的 II 讨论）。
> 问题：**一个指标的「群体参考区间」用来监测「同一个人」，到底靠不靠谱？**
> 实现 `labguard/individuality.mbt` ｜ CLI `labguard ii <CVi%> <CVtot%>`

## 公式与判读

```
II = CVi / CVg        （CVg = 个体间变异 = √(CVtot² − CVi²)）
II < 0.6  → 个体性「低」→ 群体参考区间对「个体变化监测」有用
II > 1.4  → 个体性「高」→ 需个体化参考区间（群体区间对个体监测失效）
[0.6, 1.4] → 中间
```

## 实测

| 输入 | CVg | II | 判读 |
|---|---|---|---|
| 钾：CVi=4.8，CVtot=12.7 | 11.76 | **0.41** | **低**（群体区间可用于监测） |
| 某指标：CVi=10，CVtot=12 | 6.63 | **1.51** | **高**（需个体化） |
| CVi=7，CVtot=9.9 | 7.0 | 1.0 | 中 |

**CLI 实测**：
```
$ labguard ii 4.8 12.7
II = CVi/CVg = 4.8/11.76 = 0.41 → 个体性「低」（群体参考区间对个体监测有用）
```

## 与 labguard 其他模块的关系
- **II** = 「**群体参考区间到底能不能用来监测个体**」的前置判据；
- 如果 II 低 → 群体区间可用；如果 II 高 → 该用 **PRI（个体化参考区间）** / **RCV**；
- 它把 `PRI`（个体化区间）的「**适用边界**」补上了——**不是所有指标都该「个体化」**。

## 诚实边界
- Harris 1974 的 II 用「CVi/CVg」；也有文献用「CVi/CVb」的默认说法；
- 阈值 0.6/1.4 是「经验界」（来自 Harris 及后续文献）；
- `cvge_from_sd` 可从「均值/SD + CVi」算 CVg（供没有 CVg 数据时用）。
