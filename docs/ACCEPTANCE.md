# 提交前自查报告（ACCEPTANCE）

> 依据：官网验收标准 + 《选手指南》（mooncakes `Milky2018/osc2026-guide`）自查清单。
> 日期：2026-12-25 ｜ 仓库：`CAlM123451/labguard` @ v0.1.0（mooncakes 已发布）

## 总体判断

**建议提交。** 硬性项全部满足；「加分项」中的规模（有效代码 5,157 行、137 个测试）
已超过指南提到的 4,000 行参考线。

## 硬性标准逐条

| # | 要求 | 状态 | 证据 |
|---|---|---|---|
| 1 | 有效的 MoonBit 项目 | ✅ | `moon.mod` / `moon.pkg`；`moon build --target all` 通过 |
| 2 | `moon check` / `moon test` 通过 | ✅ | `moon check --deny-warn` 零警告；`moon test --target all` 148/148（wasm、wasm-gc、js、native） |
| 3 | 已发布到 mooncakes.io | ✅ | `CAlM123451/labguard@0.1.0`（`moon search labguard` 可查） |
| 4 | 选题与实现有足够价值 | ✅ | 临床检验参考区间判定 + 危急值识别 + 中国国标区间表 + 派生计算；非玩具、非空壳 |
| 5 | 覆盖申报书的主要承诺 | ✅ | 申报书列的「解析/判定/危急值/单位换算/安全降级/报告/CLI/测试」均在仓库中可验证 |
| 6 | 开源许可证明确 | ✅ | Apache-2.0（根目录 `LICENSE`） |
| 7 | 仓库结构整洁 | ✅ | `.gitignore` 排除 `_build/`、`.mooncakes/`；无构建产物入库 |
| 8 | 提交历史合理 | ✅ | 20 个 commit，均为真实改动（feat/test/docs/fix/chore），主要贡献者 = 仓库所有者 = 申报人 |
| 9 | 可运行 | ✅ | `moon run cmd/main -- check examples/sample.txt` 与 README 所述一致 |
| 10 | 无严重正确性/性能问题 | ✅ | 全部测试通过；无 O(n²) 级性能隐患（纯线性扫描，数据规模小） |

## 加分项

| 要求 | 状态 | 证据 |
|---|---|---|
| 有效 MoonBit 源码接近或超过 4,000 行 | ✅ 5,157 行 | 非空非注释行统计 |
| `moon check --deny-warn` / `moon fmt --check` | ✅ | CI 执行 |
| `moon info` 接口差异 | ✅ | `pkg.generated.mbti` 已更新 |
| 文档/示例/README/测试质量 | ✅ | README、docs/DESIGN.md、docs/CLINICAL.md、docs/ECOSYSTEM_REVIEW.md、docs/AI_USAGE.md |
| 架构合理、注释清晰 | ✅ | 单向依赖：types ← range ← judge ← critical ← report；calc/interval/derived 独立 |
| 持续集成覆盖 check/build/test | ✅ | `.github/workflows/stable_check.yml`（ubuntu/macos/windows，debug + release） |
| 可运行示例 | ✅ | `examples/sample.txt`、`sample_bloodgas.txt` + 期望输出三件套 |
| 开源合规（移植/参考来源） | ✅ | 原创项目；README「来源与致谢」列明规则参考来源；无复制开源代码 |

## 提交前需处理的问题

无阻断项。

## 建议改进（可选）

- 可继续加血气 BE/HCO₃⁻ 派生、更多国标项目；
- `moon test --deny-warn` 已加入 CI。

## 覆盖率（moon coverage 实测）

| 文件 | 覆盖 |
|---|---|
| calc.mbt | 60/61 |
| critical.mbt | 204/208 |
| derived.mbt | 88/100 |
| interval.mbt | 57/58 |
| judge.mbt | 44/44 |
| parse.mbt | 35/35 |
| range.mbt | 158/173 |
| report.mbt | 152/152 |
| units.mbt | 122/126 |
| **库包合计** | **920/957 = 96.1%** |
（CLI main.mbt 不计入库包覆盖率）

## 对拍（CROSSCHECK）

`python scripts/cross_check.py 1000` → 总用例 1000、level 差异 0、危急值差异 0（独立 Python 参考实现 vs CLI JSON）。详见 `docs/CROSSCHECK.md`。

## 性能（moon bench 实测）

native release：`judge_value` 41.5 ns/次、`parse_range` 2.57 µs/次、`assess_critical` 2.95 µs/次、`lookup_interval` 309 ns/次、`ckd_epi_2021` 216 ns/次；详见 `docs/BENCH.md`。

## 已检查的证据（本地命令）

```
moon version --all
moon check --deny-warn          → 0 warnings
moon test --target all          → 148 passed / 0 failed（4 后端）
moon fmt --check                → ok
moon publish --dry-run          → 202 Accepted
moon run cmd/main -- check examples/sample.txt --age 40 --sex M
```

## 需要进一步确认的问题

- 赛事对「有效 MoonBit 源码行数」的具体口径（是否计入测试/注释）未在公开规则中精确说明，
  本报告按「非空非注释行」统计；
- 月赛的季度评选为事后统一评定，无需额外报名（以官方通知为准）。
