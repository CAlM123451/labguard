# 提交前自查报告（ACCEPTANCE）

> 依据：官网验收标准 + 《选手指南》（mooncakes `Milky2018/osc2026-guide`）自查清单。
> 日期：2026-12-31（复核） ｜ 仓库：`CAlM123451/labguard` @ v0.14.2（mooncakes 已发布）

## 总体判断

**建议提交。** 硬性项全部满足；「加分项」中的规模（非空行 17,818 行、450 个测试）
已超过指南提到的 4,000 行参考线。

## 官方 9 条验收标准 → 证据对照表

> 依据：12 月月赛官方群通知的验收指南 9 条。逐条给出「怎么看 / 怎么跑」，方便评审直接打勾。

| # | 官方要求 | 状态 | 怎么看 / 怎么复现 |
|---|---|---|---|
| 1 | **以 MoonBit 为主**，且 moonc ≥ 1.0.0-rc3 | ✅ | 全部源码为 `.mbt`（`labguard/` `cmd/main/` `mc/` `clean/` `demo/`）；`moon.mod` **零外部 import**；本机 `moonc v1.0.0-rc3`（`moon version --all` 可查） |
| 2 | **仓库公开** | ✅ | https://github.com/CAlM123451/labguard （`private: false`）；许可证 Apache-2.0（根目录 `LICENSE`） |
| 3 | **结构清晰** | ✅ | 五个包单向依赖：`types ← range ← judge ← critical ← report`，`calc`/`interval`/`derived` 独立；导航见 `docs/INDEX.md`、架构见 `docs/ARCHITECTURE.md` |
| 4 | **README 含目标 / 安装 / 用法 / 示例，且可复现** | ✅ | `README.mbt.md`（完整文档，mooncakes 首页同款）+ `README.md`（GitHub 首页）+ `README.en.md`；安装 `moon add CAlM123451/labguard`；`labguard/QUICKSTART.mbt.md` 的 8 个 `mbt check` 用例**会被 `moon check`/`moon test` 真编译执行** |
| 5 | **CI 覆盖检查 + 构建 + 测试** | ✅ | `.github/workflows/stable_check.yml`：`moon check --deny-warn` → fmt diff → `moon build --target all` → `native --release` → `moon test --deny-warn --target all`；macOS/Windows 也跑 test + release test |
| 6 | **至少一个可运行示例** | ✅ | `moon run cmd/main -- check examples/sample.txt`（期望输出三件套 `expected_text/markdown/json`）；另有 `case_demo.txt`、`sample_bloodgas.txt`、`sample_lis_export.csv`、`sample_lis_hl7.hl7`；在线 demo https://calm123451.github.io/labguard/demo/ |
| 7 | **完整测试** | ✅ | **450 测试 × 4 后端**（wasm / wasm-gc / js / native）全绿；三包覆盖率 **3460/3460 = 100%**（`moon coverage analyze`） |
| 8 | **已发布 mooncakes** | ✅ | `CAlM123451/labguard@0.14.2`（`moon search labguard` 可查）；GitHub Release `v0.14.2`（Latest） |
| 9 | **OSI 许可证** | ✅ | Apache-2.0（`LICENSE` + `moon.mod` 的 `license = "Apache-2.0"`） |

**自检命令（一条条跑）**：

```bash
moon version --all                       # moonc ≥ 1.0.0-rc3
moon check --deny-warn                   # 零警告
moon test --deny-warn --target all       # 450 × 4 后端
moon coverage analyze                    # 3460/3460
moon run cmd/main -- check examples/sample.txt   # 可运行示例
python scripts/cli_acceptance.py         # CLI 13 项端到端
```

## 硬性标准逐条

| # | 要求 | 状态 | 证据 |
|---|---|---|---|
| 1 | 有效的 MoonBit 项目 | ✅ | `moon.mod` / `moon.pkg`；`moon build --target all` 通过 |
| 2 | `moon check` / `moon test` 通过 | ✅ | `moon check --deny-warn` 零警告；`moon test --target all` **450/450**（wasm、wasm-gc、js、native） |
| 3 | 已发布到 mooncakes.io | ✅ | `CAlM123451/labguard@0.14.2`（`moon search labguard` 可查） |
| 4 | 选题与实现有足够价值 | ✅ | 临床检验参考区间判定 + 危急值识别 + 中国国标区间表 + 派生计算；非玩具、非空壳 |
| 5 | 覆盖申报书的主要承诺 | ✅ | 申报书列的「解析/判定/危急值/单位换算/安全降级/报告/CLI/测试」均在仓库中可验证 |
| 6 | 开源许可证明确 | ✅ | Apache-2.0（根目录 `LICENSE`） |
| 7 | 仓库结构整洁 | ✅ | `.gitignore` 排除 `_build/`、`.mooncakes/`；无构建产物入库 |
| 8 | 提交历史合理 | ✅ | 150+ 个 commit，均为真实改动（feat/test/docs/fix/chore），主要贡献者 = 仓库所有者 = 申报人 |
| 9 | 可运行 | ✅ | `moon run cmd/main -- check examples/sample.txt` 与 README 所述一致 |
| 10 | 无严重正确性/性能问题 | ✅ | 全部测试通过；无 O(n²) 级性能隐患（纯线性扫描，数据规模小） |

## 加分项

| 要求 | 状态 | 证据 |
|---|---|---|
| 有效 MoonBit 源码接近或超过 4,000 行 | ✅ 17,818 行 | 非空行统计（源码 10,677 + 测试 7,141） |
| `moon check --deny-warn` / `moon fmt --check` | ✅ | CI 执行 |
| `moon info` 接口差异 | ✅ | `pkg.generated.mbti` 已更新 |
| 文档/示例/README/测试质量 | ✅ | README、docs/DESIGN.md、docs/CLINICAL.md、docs/ECOSYSTEM_REVIEW.md、docs/AI_USAGE.md |
| 架构合理、注释清晰 | ✅ | 单向依赖：types ← range ← judge ← critical ← report；calc/interval/derived 独立 |
| 持续集成覆盖 check/build/test | ✅ | `.github/workflows/stable_check.yml` —— **三系统（ubuntu/macos/windows）都跑 `moon test --target all` + `--release`**；ubuntu 另跑 `moon build --target all` + `native --release`、fmt diff、moon info 基线、coverage（按包）、boundary_scan、unit_scan、fuzz、CLI↔JS 对拍、bench、蒙特卡洛 |
| 可运行示例 | ✅ | `examples/sample.txt`、`sample_bloodgas.txt` + 期望输出三件套（`--json`/`--md`/text 均与期望一致）；**另** `labguard/QUICKSTART.mbt.md` 的 8 个 `mbt check` 用例会被 `moon check`/`moon test` 真编译执行（450 测试含这 8 个） |
| 开源合规（移植/参考来源） | ✅ | 原创项目；README「来源与致谢」列明规则参考来源；无复制开源代码 |

## 提交前需处理的问题

无阻断项。

## 建议改进（可选）

- 可继续加血气 BE/HCO₃⁻ 派生、更多国标项目；（**已做**：BE/HCO₃⁻/SBE 派生已上线）
- `moon test --deny-warn` 已加入 CI。（**已做**，且 macos/windows 也跑 test + release test）

## 2026-12-30 复核更新（历史记录）

| 项 | 变化 |
|---|---|
| 测试 | 450 × 4 后端（新增 `labguard/QUICKSTART.mbt.md` 的 8 个 `mbt check` 活示例） |
| CI | **三系统都跑 test**（macos/windows 从「只 check+fmt」→ 也跑 `moon test --target all` + `--release`）；ubuntu 补 `moon build --target all` + `native --release` |
| 版本 | `0.14.2`（mooncakes + GitHub Release） |
| README | 新增 **Feature Matrix**（13 类能力）+ 「持续集成」说明段；`README.md` 改为指向 `README.mbt.md`（moon.mod 的 readme 同步） |
| 规则 | 42 条（+甘油三酯 ≥11.3、中性粒细胞绝对值 <0.5×10⁹/L） |

## 覆盖率（moon coverage 实测，2026-12-30）

| 文件 | 覆盖 | 文件 | 覆盖 | 文件 | 覆盖 |
|---|---|---|---|---|---|
| `audit.mbt` | 94/94 | `bland_altman.mbt` | 44/44 | `calc.mbt` | 244/244 |
| `cdl.mbt` | 39/39 | `cooccur.mbt` | 26/26 | `critical.mbt` | 528/528 |
| `delta.mbt` | 66/66 | `derived.mbt` | 137/137 | `distfit.mbt` | 43/43 |
| `hd.mbt` | 44/44 | `individuality.mbt` | 26/26 | `interval.mbt` | 138/138 |
| `judge.mbt` | 44/44 | `lis_import.mbt` | 171/171 | `lms.mbt` | 53/53 |
| `multipletests.mbt` | 24/24 | `multiscore.mbt` | 49/49 | `mvref.mbt` | 76/76 |
| `parse.mbt` | 35/35 | `personal.mbt` | 50/50 | `proximity.mbt` | 207/207 |
| `range.mbt` | 165/165 | `rcv_uncert.mbt` | 14/14 | `refci.mbt` | 34/34 |
| `report.mbt` | 225/225 | `sigma.mbt` | 31/31 | `threshold_eval.mbt` | 38/38 |
| `transference.mbt` | 27/27 | `units.mbt` | 232/232 |  |  |

**库包合计 2997/2997 = 100%**（29 个文件；`types.mbt` 0/0 为纯类型定义，不计）

三包合计：labguard 2997 + mc 134 + clean 329 = **3460/3460 = 100%**。

（CLI `cmd/main/main.mbt` 与 `demo/demo.mbt` 不计入库包覆盖率；它们由端到端对拍 / JS fuzz 覆盖。）

> 说明：为达到 100% 做了「清理死代码」而非「凑测试」：`strip_thousands` 的冗余长度判断、
> 3 段区间恒成立的 else、`format_number` 不可达的尾零 while、`units` 未用的 `'²'` 映射、
> `report` 的 `_ => Map([])` 兜底（改 `report_json_map` 直接返回 Map）、`troponin check` 的
> 不可达 `None => None`（`unwrap_or(0.0)`）、单位「未填」三元（空单位对所有规则都允许）。
> 每处都在代码里留了注释说明为什么删，改动不改变行为（测试全绿 + 对拍 0 差异）。

## 外部标准与文献

| 项 | 结果 | 文件 |
|---|---|---|
| LOINC 校验（公开 API） | **34/34** 通过（修正 5 个错码） | `docs/LOINC_VERIFY.md` |
| 规则 → PubMed 文献 | **42/42** 条规则全部有文献（人工审核：25 + 5 + 12 条补齐；原留空的 5 条已重新检索入选） | `docs/RULE_REFS.md` |
| 参考区间文献 | 12 篇（含 WS/T 402 验证 29729142） | `docs/REF_INTERVAL_LIT.md` |
| ICD-11 临床状况码 | **33/42** 条有通用 stem 码，9 条如实留空（0.14.0 起新增 12 条中 9 条补到码） | `docs/ICD11_MAP.md` |
| 每周文献刷新 | GitHub Actions 周一 03:00 UTC | `docs/lit_refresh_log.md` |

## 大规模计算（A/B/C）

- **A 敏感性热图**（50×50 网格）：假阳性 4.84–6.10%，对 CVi 不敏感；
- **B bootstrap 10,000 次**：CI 与 1000 次几乎同宽（由 n 决定）；
- **C 真实人群筛查**：NHANES 148,061 条 → 危急值 131 条（0.088%）、需核实 0。

## 已检查的证据（本地命令）

```
moon version --all
moon check --deny-warn          → 0 warnings
moon test --target all          → 450 passed / 0 failed（4 后端）
moon test --target all --release → 450 passed / 0 failed（4 后端）
moon build --target all          → wasm / wasm-gc / js / native 产出
moon build --target native --release → ok
moon fmt                         → no work to do（无 diff）
moon coverage report -f summary -p CAlM123451/labguard/labguard → 2997/2997 = 100%
moon run cmd/main -- check examples/sample.txt --age 40 --sex M
python scripts/boundary_scan.py  → 59 阈值 × 4 偏移 = 236 点，0 mismatch
python scripts/unit_scan.py      → 31/31
node scripts/fuzz_js_api.mjs     → 155,040 次 0 失败
python scripts/cross_check_js.py 1000 → 2,456 条全一致
```

## 需要进一步确认的问题

- 赛事对「有效 MoonBit 源码行数」的具体口径（是否计入测试/注释）未在公开规则中精确说明，
  本报告按「非空非注释行」统计；
- 月赛的季度评选为事后统一评定，无需额外报名（以官方通知为准）。

## 2026-12-31 正确性复查（本轮）

针对「100% 行覆盖但语义仍有盲区」做了一轮独立审查，修复血细胞 `/L` 量纲、派生计算单位、
参考限秩事件、Jarque–Bera 中心矩、千分位截断、CPS 溢出、CLI 选项顺序及验证脚本假阳性问题。
详细变更见 `CHANGELOG.md` 的 Unreleased 段。

| 复核项 | 实测结果 |
|---|---|
| 静态检查 / 格式 / 接口 | `moon check --deny-warn` 通过；`moon fmt` 无 diff；`moon info` 后 `.mbti` 无 diff |
| 构建 | `moon build --target all`、native release 均成功 |
| 测试 | debug 与 release 均为 **450/450 × 4 后端** |
| 覆盖率 | labguard **2997/2997**、mc **134/134**、clean **329/329**，合计 **3460/3460 = 100%** |
| 扫描与对拍 | 边界 **236 点 0 mismatch**；单位 **31/31**；Python 对拍 **200 组 0 差异**；CLI↔JS **300 行 / 715 条一致** |
| JS fuzz | **155,040 次 0 失败**；另以 `1e308/-1e308` 验证 CPS 返回可解析的错误 JSON，不输出 Infinity |
| 性能 | 6 条 bench 均在阈值内；命令失败、缺项、重复、超阈值四种分支已用桩验证退出码 |
| 模拟 | RCV 假阳性率符合理论；CPS 独立模型平均误差 **0.0002**；PRI 四组覆盖率 **94.98%–95.01%** |
| CLI 端到端 | 缺路径 / 未知选项 / 文件不存在均退出 **1**；`--json` 前置或后置输出完全一致，危急值退出 **2** |

## 2026-12-31 第二轮：验收差距修复

第二轮重点处理可复现的剩余风险，而非增加功能数量：

- `audit` 与 `check --audit` 统一先按国标单位换算再判定；支持血糖、BUN、胆红素、无机磷、HCO₃⁻ 的等价单位，异量纲明确未覆盖。
- `analyte_key` 复用统一 `name_key`，修复多单词英文名称仅删除第一个空格的问题；补 `Blood Urea Nitrogen` 与 analyte/规则 ID 映射。
- 用法错误、参数错误、读文件错误统一退出 **1**，并保留 LOINC/共现等正常输出路径。
- 新增 `scripts/cli_acceptance.py`（13 项端到端断言）并接入 Ubuntu CI；pre-commit 增加 fmt、`check --deny-warn` 与 native 测试；忽略 Python 缓存。

复跑结果：**450/450 × 4 后端**；三包覆盖 **3460/3460 = 100%**；CLI 验收 **13/13**。

## 2026-12-31 第三轮：GPU/CPU 扩量（EVIDENCE 补到 16 条）

- **GPU 脚本可复现**：20 个 `scripts/*_gpu.py` 加 `scripts/_gpu_compat.py` —— 有 cupy 用 GPU，没有自动回退 numpy；`LABGUARD_OUT` 防覆盖已发布证据（`docs/GPU_USES.md` 第六节）。
- **阈值网格 14 → 22 条规则**（NHANES BIOPRO + CBC 两文件）：`docs/THRESHOLD_GRID.md`、新增 `docs/threshold_grid_full.json`；`threshold_grid_gpu.json` 为历史结果保持不动。
- **置换检验 p 值**：NHANES 17 分析物 × 性别置换 **B=100,000**（GPU 74.6s）→ `docs/perm_pvalue.json`、`docs/SCREENING.md`；EVIDENCE 新增第 16 条。
- **规模扩量**：对拍 1000 → **10000 组**（0 差异）；JS fuzz 33,040 → **155,040 次**（0 失败，最慢 8.16 ms）。
- 文档数仍 **77**（未新增 .md；新增的是 2 个脚本 + 2 个 json）。
