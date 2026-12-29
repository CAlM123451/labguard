# EVIDENCE：14 条可复现证据（评审要的「凭什么信」）

> 一页纸：**每条都给出「结论 + 怎么复现 + 结果文件」**。评审可逐条跑命令核验。
> 复现前提：`moon test` / `moon coverage`（MoonBit 工具链）、`python scripts/*.py`（Python3 + numpy/pandas/sklearn）、`node scripts/*.mjs`（Node ≥ 20）。

| # | 证据 | 结论（实测） | 复现命令 | 结果文件 |
|---|---|---|---|---|
| 1 | **测试 + 覆盖率** | **420 测试 × 4 后端全绿**；三包 **100%**（labguard 2740 / mc 134 / clean 329 = **3203/3203**） | `moon test --deny-warn --target all`；`moon coverage analyze` | `docs/ACCEPTANCE.md` |
| 2 | **独立参考实现对拍** | 随机 **1000 组** 输入 → level 差异 **0**、危急值差异 **0** | `python scripts/cross_check.py 1000` | `docs/CROSSCHECK.md` |
| 3 | **1000 万次蒙特卡洛** | RCV 假阳性率 vs 理论：**最大偏差 0.023pp**（μ 判据） | `python scripts/big_monte_carlo.py 10000000` | `docs/BIG_MC.md`、`docs/big_mc_result.json` |
| 4 | **NHANES 真实数据（26,673 行 × 17 分析物）** | 落在 WS/T 404 区间：**钾 95.08%**（bootstrap 95% CI [94.81, 95.34]）、钙 97.22%、胆红素 98.75% | `python scripts/nhanes_bootstrap17.py` | `docs/SCREENING.md`、`docs/bootstrap_gpu.json` |
| 5 | **真实人群筛查** | NHANES **148,061** 条 → 危急值 **131 条（0.088%）**、需核实 0；扩展 **419,378** 条 → 384 条（0.092%） | `python scripts/false_positive_screen.py` | `docs/SCREENING.md` |
| 6 | **GPU 校准（4090）** | TrendScore 阈值 ≥60 **假阳性 31.88%**（被证伪 → 改 ≥95）；CPS 公式与模拟吻合 **<0.02pp**；MAS P95 **75.5** | `python scripts/trend_calibrate_gpu.py 20000000` 等 | `docs/TREND_CALIBRATION.md`、`CPS_CALIBRATION.md`、`MAS_CALIBRATION.md` |
| 7 | **阈值网格（14 规则 × NHANES）** | 阈值调一档 → 命中率差 **10~100 倍**（血钾 3.0→0.16% vs 3.5→4.71%） | `python scripts/threshold_grid_gpu.py` | `docs/THRESHOLD_GRID.md` |
| 8 | **LOINC 校验（公开 API）** | **34/34** 通过；**抓出并修正 5 个错码**（如 β2MG 1959-6→83078-6、BE 1960-4→19235-1） | `python scripts/loinc_verify.py` | `docs/LOINC_VERIFY.md` |
| 9 | **文献出处（NCBI E-utilities）** | 30 规则 → 25 篇 PubMed 入选（人工审核，5 条留空）；参考区间 12 篇；RCV 原始文献 **PMID 6848276** | `python scripts/rule_refs_lookup.py`；`python scripts/ref_interval_lit.py` | `docs/RULE_REFS.md`、`REF_INTERVAL_LIT.md` |
| 10 | **跨标准 / 多数据源** | LOINC 34/34、ICD-11 24/30、6 份公开数据 **43 万条**（NHANES/HCV/CKD/BUPA/ILPD/Hepatitis） | `python scripts/hcv_screen.py` 等 | `docs/DATA_POLICY.md`、`HCV_SCREEN.md` 等 |
| 11 | **JS 接口模糊测试** | **33,074 次**调用（随机结构化 20k + 怪异输入 + 随机字节 3k + audit 5k + proximity 5k）→ **0 失败**；最慢 5~7 ms；抓到并修掉 **2 个 JSON 转义 bug** | `node scripts/fuzz_js_api.mjs docs/fuzz_js_api.json` | `docs/FUZZ_JS_API.md`、`docs/fuzz_js_api.json` |
| 12 | **CLI ↔ JS 端到端对拍** | 同一份输入（**1,000 行 / 2,456 条**）→ CLI(native) 与浏览器端 JS 模块输出 **全一致**（`identical: true`） | `python scripts/cross_check_js.py 1000` | `docs/CROSSCHECK_JS.md`、`docs/cross_check_js.json` |
| 13 | **真实人群 CPS 暴露率** | NHANES **5,896 人**：危急值 **28（0.47%）**、CPS 临近 **107（1.81%）**；90% 来自血钾；仅 1 人同时 2 项临近 | `node scripts/cps_real_world.mjs` | `docs/CPS_REAL_WORLD.md`、`docs/cps_real_world.json` |
| 14 | **阈值开闭自动比对（边界扫描 v2）** | **24 个阈值 × 4 个偏移 = 96 个边界点**：外侧（±1e-6/1e-4/1e-2）**96/96 命中**；恰好阈值按 `desc` 的 `≤/≥` 或 `</>` 判定 **0 mismatch**（脚本不一致即退出 1） | `python scripts/boundary_scan.py` | `docs/BOUNDARY_SCAN.md`、`docs/boundary_scan.json` |

## 额外（不是「声称」而是「修过的 bug」）

- **BUGS_FOUND 27 条（+ 2026-12-29 新修 6 类，共 33 条）**：CPS 公式（反射原理→独立模型）、TrendScore 阈值证伪、LDH 被乳酸规则误吃、
  next_f64 死循环、normal_cdf 忘 x/√2、CSV 解析 StringBuilder 不清空、**JSON 控制字符没转义 / `\u00XX` 丢位**……都在 `docs/BUGS_FOUND.md`。
- **10 项 GPU 验证**：见 `docs/GPU_BATCH2/3/4.md`。

## 一句话

> **没有「外部采用」（0 star）**，但**「凭什么信」有 14 条可复现证据**：
> **420 测试 / 100% 覆盖 / 对拍 0 差异 / 1000 万次 MC / NHANES 419k 条 / GPU 校准（含证伪自己的阈值）/
> LOINC 34/34（修 5 错码）/ PubMed 出处 / 6 份公开数据 / 3.3 万次模糊测试 / CLI↔JS 对拍 0 差异 / 33 个修过的 bug**。
