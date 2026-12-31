# EVIDENCE：16 条可复现证据（评审要的「凭什么信」）

> 一页纸：**每条都给出「结论 + 怎么复现 + 结果文件」**。评审可逐条跑命令核验。
> 复现前提：`moon test` / `moon coverage`（MoonBit 工具链）、`python scripts/*.py`（Python3 + numpy/pandas/sklearn）、`node scripts/*.mjs`（Node ≥ 20）。

| # | 证据 | 结论（实测） | 复现命令 | 结果文件 |
|---|---|---|---|---|
| 1 | **测试 + 覆盖率** | **450 测试 × 4 后端全绿**；三包 **100%**（labguard 2997 / mc 134 / clean 329 = **3460/3460**；库包文件 100%） | `moon test --deny-warn --target all`；`moon coverage analyze` | `docs/ACCEPTANCE.md` |
| 2 | **独立参考实现对拍** | 随机 **10000 组** 输入 → level 差异 **0**、危急值差异 **0** | `python scripts/cross_check.py 10000` | `docs/CROSSCHECK.md` |
| 3 | **1000 万次蒙特卡洛** | RCV 假阳性率 vs 理论：**最大偏差 0.023pp**（μ 判据） | `python scripts/big_monte_carlo.py 10000000` | `docs/BIG_MC.md`、`docs/big_mc_result.json` |
| 4 | **NHANES 真实数据（26,673 行 × 17 分析物）** | 落在 WS/T 404 区间：**钾 95.08%**（bootstrap 95% CI [94.81, 95.34]）、钙 97.22%、胆红素 98.75% | `python scripts/nhanes_bootstrap17.py` | `docs/SCREENING.md`、`docs/bootstrap_gpu.json` |
| 5 | **真实人群筛查** | NHANES **148,061** 条 → 危急值 **131 条（0.088%）**、需核实 0；扩展 **419,378** 条 → 384 条（0.092%） | `python scripts/false_positive_screen.py` | `docs/SCREENING.md` |
| 6 | **GPU 校准（4090）** | TrendScore 阈值 ≥60 **假阳性 31.88%**（被证伪 → 改 ≥95）；CPS 公式与模拟吻合 **<0.02pp**；MAS P95 **75.5** | `python scripts/trend_calibrate_gpu.py 20000000` 等 | `docs/TREND_CALIBRATION.md`、`CPS_CALIBRATION.md`、`MAS_CALIBRATION.md` |
| 7 | **阈值网格（22 规则 × NHANES，BIOPRO+CBC）** | 阈值调一档 → 命中率差 **10~100 倍**（血钾 3.0→0.16% vs 3.5→4.71%；甘油三酯 5.6→1.55% vs 11.3→0.14%）；22/42 条有公开列，20 条如实留空 | `python scripts/threshold_grid_full.py`（初版 14 条见 `threshold_grid_gpu.py`） | `docs/THRESHOLD_GRID.md`、`docs/threshold_grid_full.json` |
| 8 | **LOINC 校验（公开 API）** | **34/34** 通过；**抓出并修正 5 个错码**（如 β2MG 1959-6→83078-6、BE 1960-4→19235-1） | `python scripts/loinc_verify.py` | `docs/LOINC_VERIFY.md` |
| 9 | **文献出处（NCBI E-utilities）** | **42/42** 规则 → 42 篇 PubMed（人工审核；25+5+12 三批补齐）；参考区间 12 篇；RCV 原始文献 **PMID 6848276** | `python scripts/rule_refs_lookup.py`；`python scripts/ref_interval_lit.py` | `docs/RULE_REFS.md`、`REF_INTERVAL_LIT.md` |
| 10 | **跨标准 / 多数据源** | LOINC 34/34、ICD-11 **33/42**、6 份公开数据 **43 万条**（NHANES/HCV/CKD/BUPA/ILPD/Hepatitis） | `python scripts/hcv_screen.py` 等 | `docs/DATA_POLICY.md`、`HCV_SCREEN.md` 等 |
| 11 | **JS 接口模糊测试** | **155,040 次**调用（随机结构化 100k + 怪异输入 40 + 随机字节 15k + audit 20k + proximity 20k）→ **0 失败**；最慢 8.16 ms；抓到并修掉 **2 个 JSON 转义 bug** | `node scripts/fuzz_js_api.mjs docs/fuzz_js_api.json` | `docs/FUZZ_JS_API.md`、`docs/fuzz_js_api.json` |
| 12 | **CLI ↔ JS 端到端对拍** | 同一份输入（**1,000 行 / 2,456 条**）→ CLI(native) 与浏览器端 JS 模块输出 **全一致**（`identical: true`） | `python scripts/cross_check_js.py 1000` | `docs/CROSSCHECK_JS.md`、`docs/cross_check_js.json` |
| 13 | **真实人群 CPS 暴露率** | NHANES **5,896 人**：危急值 **28（0.47%）**、CPS 临近 **107（1.81%）**；90% 来自血钾；仅 1 人同时 2 项临近 | `node scripts/cps_real_world.mjs` | `docs/CPS_REAL_WORLD.md`、`docs/cps_real_world.json` |
| 14 | **阈值开闭自动比对（边界扫描 v2）** | **59 个阈值 × 4 个偏移 = 236 个边界点**（覆盖 42 规则中 41 条阈值型；仅 troponin 依赖参考上限不适用）：外侧（±1e-6/1e-4/1e-2）**命中**；恰好阈值按 `desc` 的 `≤/≥` 或 `</>` 判定 **0 mismatch**（脚本不一致即退出 1；已进 CI） | `python scripts/boundary_scan.py` | `docs/BOUNDARY_SCAN.md`、`docs/boundary_scan.json` |
| 15 | **单位/全角/BUN 口径扫描（UNIT_SCAN）** | **31 条断言 31/31 通过**：全角输入 6、红细胞 `×10^6/μL` 6、BUN/尿素氮 `mg/dL` 口径 6、比值/经皮/粪便/易混名 13；抓出 **10 类真 bug**（BUGS_FOUND #34–#43：红细胞单位误 ÷1e6、全角漏判、BUN ÷6 误报、比值冒号/「比」、上标 ⁶、经皮氧、粪便白细胞、G6PD/FDP/磷脂…） | `python scripts/unit_scan.py` | `docs/UNIT_SCAN.md`、`docs/unit_scan.json` |

| 16 | **置换检验 p 值（性别差异）** | NHANES 17 分析物 × 性别置换 **B=100,000**（GPU 74.6s）：**17/17 全部 p < 1e-5**；差异最大的 CK +99.6 / 尿酸 +70.1 / 肌酐 +20.0 与临床已知性别差异一致；同时说明「显著≠有意义」（n≈25k 时 0.016 的钙差也显著）→ 支持参考区间按性别分列 | `python scripts/perm_pvalue_gpu.py`（无 GPU 自动回退 numpy，`LABGUARD_B=20000` 先验证；种子固定可复现） | `docs/perm_pvalue.json`、`docs/SCREENING.md` |

## 额外（不是「声称」而是「修过的 bug」）

- **BUGS_FOUND 27 条（+ 2026-12-29 新修 6 类 + 2026-12-30 新修 10 类，共 43 条）**：CPS 公式（反射原理→独立模型）、TrendScore 阈值证伪、LDH 被乳酸规则误吃、
  next_f64 死循环、normal_cdf 忘 x/√2、CSV 解析 StringBuilder 不清空、**JSON 控制字符没转义 / `\u00XX` 丢位**……都在 `docs/BUGS_FOUND.md`。
- **10 项 GPU 验证**：见 `docs/GPU_BATCH2/3/4.md`。

## 一句话

> **没有「外部采用」（0 star）**，但**「凭什么信」有 16 条可复现证据**：
> **450 测试 / 100% 覆盖 / 对拍 0 差异 / 1000 万次 MC / NHANES 419k 条 / GPU 校准（含证伪自己的阈值）/
> LOINC 34/34（修 5 错码）/ PubMed 出处 / 6 份公开数据 / 15.5 万次模糊测试 / CLI↔JS 对拍 0 差异 / 236 个边界点 0 mismatch / 43 个修过的 bug**。
>
> 证据 14+15 是 2026-12-30 新增：**边界扫描扩到 59 阈值（236 点）+ 单位/全角/BUN 扫描（31 断言）**，同日抓出 10 类误报/漏报（#34–#43）。
>
> 证据 7+16 于 2026-12-31 扩量：**阈值网格 14 → 22 条规则（接 BIOPRO+CBC 两文件）**、**置换检验 p 值（B=100,000）**；同一日对拍 1000→10000 组、JS fuzz 33,040→155,040 次（0 失败）。
> GPU 脚本已加 numpy 回退（`docs/GPU_USES.md` 第六节）：没有 4090 的评审机器也能复现，`LABGUARD_FORCE_NUMPY=1` 强制走 CPU 路径。
