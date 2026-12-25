# 性能基准（BENCH）

> 运行：`moon bench --target native -p CAlM123451/labguard/labguard`
> 环境：Windows x86_64 ｜ MoonBit `moonc v1.0.0-rc3` ｜ 2026-12-25 ｜ native 后端 `--release`

`labguard/bench_test.mbt` 提供 1 个 `@bench.T` 测试块，覆盖 6 条核心路径（每项 `count=10`，取 mean ± σ）：

```
name                     time (mean ± σ)          range (min … max)
parse_range x1000        2.57 ms  ± 128.55 µs     2.37 ms … 2.78 ms   in 10 × 40 runs
judge_value x1000        41.54 µs ± 1.18 µs       39.94 µs … 43.84 µs in 10 × 2541 runs
assess_critical x1000    2.95 ms  ± 101.93 µs     2.79 ms … 3.13 ms   in 10 × 35 runs
analyze 5 items x100     3.86 ms  ± 700.31 µs     3.20 ms … 5.15 ms   in 10 × 32 runs
lookup_interval x1000    309.40 µs ± 6.97 µs      303.25 µs … 323.23 µs in 10 × 333 runs
ckd_epi_2021 x1000       216.04 µs ± 20.57 µs     199.29 µs … 267.00 µs in 10 × 496 runs
```

## 怎么读

- **单条判定 `judge_value` ≈ 41.5 ns**（41.54 µs / 1000）——最简单的纯函数路径；
- **参考范围解析 `parse_range` ≈ 2.57 µs/条**（含字符串归一化 + 拆分 + 浮点解析），是纯判定路径的 ~60 倍，
  这是字符串处理的固有成本；一个 5 条的样例报告（`analyze 5 items`）≈ 3.86 ms / 100 次 ≈ **38.6 µs/条**（含解析、判定、危急值、汇总）；
- **`assess_critical` ≈ 2.95 µs/条**（遍历 25 条规则 + 名称匹配 + 单位换算）；
- **`lookup_interval` ≈ 309 ns/次**（线性扫 63 条表项）；**`ckd_epi_2021` ≈ 216 ns/次**（含 3 次 pow + 除法）。

## 结论

- 量级都在**微秒级**：一份 30 条的检验单全流程 < 1 ms，完全不构成性能瓶颈；
- 最慢的是 `parse_range`（字符串归一化），如需优化可缓存 `normalize_range_text` 的结果——目前无必要；
- 基准覆盖了「解析 → 判定 → 危急值 → 汇总」主链路与两个派生/查询入口，可用于回归对比。

## 复现

```bash
moon bench --target native -p CAlM123451/labguard/labguard
```

> 注：`moon bench` 需 `@bench.T` 形式的 `test "..." (b : @bench.T) { b.bench(...) }`；
> 普通 `test "..."` 块不会被 `moon bench` 选中（本仓库早期误用 `@bench.Bench` 即此原因）。
