# 参考区间的完整闭环：建 → 验 → 用

> 这是 labguard 的「临床实验室工作流」叙事：**如何从 0 建立本院参考区间 → 验证能不能用 → 用它判定**。
> 三步各有工具：① `scripts/ref_interval_ref.py`（CLSI C28-A3）② `validate_interval`（WS/T 402）③ `lookup_interval` + `judge_item`。

## 为什么要闭环

参考区间**不是抄来的**，也不能**随便用**：
- **建立**：按 CLSI C28-A3（≥120 名合格参考个体，非参数 2.5%–97.5%）或 WS/T 402 方法；
- **验证**：外部区间（WS/T 404 等）用于本室前，按 WS/T 402 验证（20 名超出 ≤2 个，或 >20 名超出 ≤10%）；
- **使用**：用区间判定 低/正常/高（`judge_item`），并用 `check --ref` 自动补全空参考范围；
- **对照**：用真实公开数据（NHANES）看跨人群稳健性；不同 → 必须本地化。

## 三步走（每步都能复现）

### ① 建：CLSI C28-A3 参考区间计算（Python + numpy）

```bash
python scripts/ref_interval_ref.py examples/reference_sample_synthetic.csv --col potassium_mmol_L
```

输出（合成演示数据 140 个值，**非真实患者**）：
```
样本数 n = 140（CLSI C28-A3 建议 ≥120）
非参数（CLSI C28-A3 推荐）: 3.539 ~ 4.96   → labguard 文本: 3.539-4.96
参数（正态）: 均值 4.282 ± 1.96×SD(0.3873) → 3.523 ~ 5.041
参数（对数正态）: 3.563 ~ 5.104
异常值（Tukey 1.5 IQR）: 1 个 → [5.34]
```
→ 得到区间文本 `3.539-4.96`，就是 ② 的输入。

### ② 验：WS/T 402 验证（MoonBit 库 + CLI）

```bash
# 命令行给 20 个值（超出 ≤2 通过）
moon run cmd/main -- validate 血清钾 30 M 4.0 4.1 ... 5.5
# 从 CSV 读（140 个值：超出 4 个 = 2.86% ≤ 10% → 通过）
moon run cmd/main -- validate 血清钾 30 M --file examples/reference_sample_synthetic.csv
```
→ `样本 140 个，超出 4 个，超出比例 2.86% / 通过：共 140 名，超出 4 个（2.86% ≤ 10%）→ 通过验证`

### ③ 用：判定 + 自动补全 + 对照

```bash
# 用国标表自动补参考范围 + 派生 + 危急值
moon run cmd/main -- check examples/case_demo.txt --ref --age 62 --sex M
```
→ 15 项判定 + 2 项危急值（血钾 6.3、乳酸 4.6）+ 4 个派生（eGFR 34.85 G3b…）

**跨人群对照**：`python scripts/nhanes_analysis.py`（NHANES 2017-2018，5896 行）→ 钾 96.7% / 钙 97.6% / 胆红素 98.0% 落在 WS/T 404 内；肌酐 77.2% 说明「需 ID-MS 溯源 + 本地化」。

## 一张图

```
  [本院参考个体数据 n≥120]
        │  <-- ① 建：ref_interval_ref.py（CLSI C28-A3 非参数 2.5–97.5%）
        ▼
  本院区间（文本 "3.539-4.96"）
        │  <-- ② 验：labguard validate（WS/T 402：20 名 ≤2 / >20 名 ≤10%）
        ▼
  验证通过的区间 → interval_table()（或 check --ref 自动补）
        │
        ├─ ③ 用：judge_item → 低/正常/高（依据可复核）
        └─ ④ 对照：NHANES 公开数据（跨人群稳健性）→ 不吻合则回到 ①
```

## 这套闭环为什么值钱

- **不是「我写了个解析器」**，而是把临床实验室**建立-验证-使用参考区间**的真实流程做成了可执行工具；
- **与 WS/T 402 / CLSI C28-A3 对齐**（标准号写进代码/文档）；
- **有真实数据**（NHANES）做外部对照，并**给出「为什么必须本地化」的实证**（肌酐 77.2%）。
