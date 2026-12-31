# 架构（ARCHITECTURE）

> 面向评审：一页看懂 labguard 的模块、依赖方向、数据流与扩展点。
> 数据/公式依据见 `docs/CLINICAL.md`，设计取舍见 `docs/DESIGN.md`。

## 1. 分层视图

```
  输入文本（| / Tab / 逗号，四列）
        │
        ▼
  ┌─────────────┐     parse.mbt（文本 → LabItem[]）
  │  parse      │
  └──────┬──────┘
         ▼
  ┌─────────────┐   ┌──────────────┐   ┌──────────────┐
  │ range.mbt   │◄──│ judge.mbt    │   │ units.mbt    │
  │ 解析/归一化  │   │ 判 低/正常/高 │   │ 单位换算      │
  └──────┬──────┘   └──────┬───────┘   └──────┬───────┘
         │                 │                  │
         ▼                 ▼                  ▼
  ┌─────────────┐   ┌────────────────────────────────────┐
  │ interval.mbt│   │ critical.mbt（42 条规则 + source）  │
  │ 国标区间表   │   │ assess_critical → hit / verify      │
  │ WS/T 404/780│   └──────────────┬─────────────────────┘
  │ + WS/T 402  │                  │
  └──────┬──────┘                  │
         │                         ▼
         │            ┌─────────────────────────┐
         │            │ report.mbt              │
         │            │ analyze / 文本/JSON/MD   │
         │            │ fill_ranges_from_standard│
         │            │ report_to_json_with_derived│
         │            └───────────┬─────────────┘
         │                        │
         ▼                        ▼
  ┌─────────────┐      ┌──────────────────────┐
  │ calc.mbt    │      │ derived.mbt          │
  │ eGFR/校正钙  │◄─────│ 自动派生 + 序列化     │
  │ AG/渗透压/   │      └──────────────────────┘
  │ A-a/PF/HCO3/ │
  │ SBE          │
  └──────┬───────┘
         ▼
  cmd/main/main.mbt（CLI：check / rules / rules-src / calc / interval / validate）
```

**依赖方向单向、无环**（`moon.pkg` 里只依赖 `moonbitlang/core/{string,json,math}`；`@bench` 是 test-only 导入）。
`calc` / `interval` 相互独立，`derived` 依赖 `calc` + `name_key`，`report` 依赖 `derived` 与 `critical`。

## 2. 数据流（一次 `check`）

```
文件文本
  └─ parse_items ──► LabItem[]（name / value / unit / range）
        │
        ├─(--ref) fill_ranges_from_standard ──► 空 range 用 WS/T 404/780 补全
        │
        ├─ analyze ──► Report{ items, criticals, verifies, 计数 }
        │      ├─ judge_item：parse_number + parse_range → Low/Normal/High（或 None）
        │      └─ assess_critical：名称匹配 → 单位换算 → 阈值 → hit / verify
        │
        └─ derive_notes（给了 --age/--sex 才派生）
               eGFR / 校正钙 / AG / 渗透压 / HCO₃⁻ / SBE
                    │
                    ▼
  渲染：report_to_text / report_to_json(_with_derived) / report_to_markdown
        + derived_to_text / derived_to_json / derived_to_markdown
        │
        ▼
  退出码：0（无危急值）/ 2（有危急值）/ 1（参数或读文件错误）
```

## 3. 模块职责一览

| 模块 | 关键导出 | 说明 |
|---|---|---|
| `types.mbt` | `RangeForm` `Level` `LabItem` `Judgement` `CriticalHit` `CriticalAssessment` | 纯数据模型，`#derive(Debug, Eq)` |
| `range.mbt` | `parse_range` `parse_number`（pub）`range_to_text` `format_number` | 全角/符号归一化、负数区间、千分位 |
| `judge.mbt` | `judge_value` `judge_item` `level_text` `level_arrow` | 开闭边界严格区分 |
| `units.mbt` | `convert_to_standard` | 42 条规则 × 单位键；不识别返回 `None` |
| `critical.mbt` | `assess_critical` `list_critical_rules` `list_critical_rule_sources` | 42 条规则 + 每条 `source` |
| `calc.mbt` | `ckd_epi_2021` `egfr_stage` `corrected_calcium` `anion_gap` `plasma_osmolarity` `aa_gradient` `pf_ratio` `hco3_from_ph_paco2` `standard_base_excess` | 全部带非法输入保护（`None`） |
| `interval.mbt` | `lookup_interval` `validate_interval` `validate_interval_by_name` `analyte_key` | WS/T 404/780 表 + WS/T 402 验证 |
| `derived.mbt` | `derive_notes` `derived_to_json` `derived_to_text` `derived_to_markdown` | 缺项标「未计算：缺 X」 |
| `report.mbt` | `analyze` `report_to_text/json/markdown` `report_to_json_with_derived` `fill_ranges_from_standard` | 三格式渲染 |
| `cmd/main` | CLI | 6 个子命令 |

## 4. 扩展点（怎么加一条规则 / 一个项目 / 一个公式）

1. **加危急值规则**：在 `critical.mbt` 的 `critical_rules()` 里加一条 `CriticalRule`（id/label/desc/source/matches/check），在 `units.mbt` 的 `match rule_id` 加单位分支 → 补 3 组测试（边界/换算/排除项）。
2. **加参考区间**：`interval.mbt` 的 `interval_table()` 加 `IntervalRow`（带 `source` 标准号），`analyte_key` 加别名 → 补查询测试。
3. **加临床公式**：`calc.mbt` 加 `pub fn`，非法输入返回 `None`，在 `calc_test.mbt` 用 Python 独立复算写期望。
4. **加派生**：`derived.mbt` 的 `derive_notes` 加一段（缺项给 `missing`），必要时 `CLI --age/--sex` 触达。

## 5. 质量工程

| 项 | 现状 |
|---|---|
| 测试 | 450 个，4 后端（wasm / wasm-gc / js / native） |
| 覆盖率 | 库包行覆盖 100%（`moon coverage`） |
| 基准 | `moon bench --target native -p CAlM123451/labguard/labguard`，6 条路径，见 `docs/BENCH.md` |
| CI | `.github/workflows/stable_check.yml`：fmt diff、check --deny-warn、build、test --deny-warn（debug+release）、`moon info` 接口基线、覆盖率 summary、单位/边界扫描、RCV/CPS/PRI 模拟验证 |
| 依赖 | 仅 `moonbitlang/core`（json/string/math）+ `@bench`(test) |
