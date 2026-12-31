# 文档索引（给评审的阅读路径）

> 第一次看 labguard？按这个顺序读，5 分钟能了解全貌。

## 必读（3 个文件）

| 文件 | 内容 | 读多久 |
|---|---|---|
| [README.md](../README.md) | 项目是什么、30 秒快速开始、CLI 用法、规则表 | 3 分钟 |
| [docs/ACCEPTANCE.md](ACCEPTANCE.md) | 验收硬性项逐条自查（10/10 通过）+ 加分项 + 覆盖率/对拍/性能数据 | 2 分钟 |
| [docs/ARCHITECTURE.md](ARCHITECTURE.md) | 分层依赖图、一次 check 的数据流、扩展点 | 2 分钟 |

## 按评审维度（01–04 各 25 分）

| 维度 | 看这里 |
|---|---|
| **01 工程深度与实现强度** | README（功能范围）、`docs/CLINICAL.md`（阈值/公式出处）、`docs/ACCEPTANCE.md`（规模 17,818 有效行 / 450 测试） |
| **02 技术贡献与攻关** | `docs/DESIGN.md`（取舍：不猜/开闭边界/负数区间/单位换算）、`docs/CLINICAL.md`（公式与争议）、`docs/BUGS_FOUND.md`（修过的 27 个真实缺陷 + 2026-12-29 新增 6 条） |
| **03 生态增量** | `docs/ECOSYSTEM_REVIEW.md`（查重：mooncakes 无同款 + 价值 3 句话）、`docs/COMPARISON.md`（vs LIS/Python 对照） |
| **04 开发与验证能力** | `docs/CROSSCHECK.md`（对拍 10000 组 0 差异）、`docs/BENCH.md`（bench）、`docs/AI_USAGE.md`（AI 可解释）、ACCEPTANCE 覆盖率 100%（2997/2997） |

## 全部文档

| 文件 | 一句话 |
|---|---|
| `README.md` | 入口：功能、快速开始、CLI、规则表、目录结构 |
| `docs/ARCHITECTURE.md` | 架构与扩展点 |
| `docs/USE_CASES.md` | 5 个真实使用场景（可复制命令 + 真实输出） |
| `docs/SCENARIOS.md` | **使用场景深度版：LIS/仪器 vs labguard 分工；audit/diff/儿童/RCV/CPS** |
| `docs/LIS_IMPORT.md` | 接 LIS/仪器数据：HL7 v2 ORU / CSV / LOINC→中文名 |
| `docs/PRI_TREND.md` | 新算法：个体化参考区间 PRI + 趋势评分 TrendScore |
| `docs/DISTFIT.md` | 新算法：分布拟合 DistributionFit + 多指标联合评分 MAS |
| `docs/TREND_CALIBRATION.md` | **GPU（4090）校准 TrendScore 阈值**（2000 万次：≥60 假阳性 31.88%） |
| `docs/CPS_CALIBRATION.md` | **GPU 校准 CPS 分级阈值**（A 16~50% / B 2~16% / C / D） |
| `docs/MAS_CALIBRATION.md` | **GPU 校准 MAS 分界**（NHANES 26,673 人：P95 75.5 / P99 91.5） |
| `docs/GPU_USES.md` | **4090 GPU 用途调研**（别人怎么用 + 我们能用的 4 类） |
| `docs/THRESHOLD_GRID.md` | **GPU 规则阈值网格搜索**（22 规则 × 阈值 → 人群命中率；BIOPRO+CBC） |
| `docs/ML.md` | 小而有意义的 ML：CKD 400 例 逻辑回归 + 特征重要性（AUC 0.987） |
| `docs/GPU_BATCH2.md` | **4090 大炮第二轮**：bootstrap 100 万 / 置换检验 / 敏感性网格 |
| `docs/GPU_BATCH3.md` | **4090 大炮第三轮**：MAS 理论分布 + 多规则联合暴露率（≥2 条 8 人） |
| `docs/GPU_BATCH4.md` | **4090 大炮第四轮**：A 联合调参 / B 边界扫描 / C 参考区间 CI / D MAS-AUC（0.337） |
| `docs/BOUNDARY_SCAN.md` | 边界扫描：59 阈值（236 点）±1e-6 正确 + 开闭与 desc 逐条比对（0 mismatch） |
| `docs/UNIT_SCAN.md` | 单位/全角/BUN 口径扫描：31 条断言 31/31（抓出 10 类误报/漏报，BUGS_FOUND #34–#43） |
| `docs/ALGORITHMS.md` | **5 个自研算法 + 3 次 GPU 校准 一页汇总** |
| `docs/REF_SOURCES.md` | 规则/公式的 PubMed 文献出处 |
| `docs/SCREENING.md` | A 敏感性 / B bootstrap / C 真实人群筛查 |
| `docs/RULE_REFS.md` | 42 条规则 → PubMed 文献（人工审核 42/42） |
| `docs/ICD11_MAP.md` | 危急值 → ICD-11 临床状况码（33/42） |
| `docs/LOINC_VERIFY.md` | 34 个 LOINC 码的官方全名校验（34/34，修正 5 个错码） |
| `docs/REF_INTERVAL_LIT.md` | 参考区间建立/验证的原始文献（12 篇） |
| `docs/lit_refresh_log.md` | 每周 PubMed 文献刷新日志 |
| `docs/RCV_HEATMAP.md` | 50×50 RCV 热图（抽样表） |
| `docs/DESIGN.md` | 设计取舍（为什么这样写） |
| `docs/CLINICAL.md` | 临床出处：WS/T 404/780、危急值共识、公式与争议 |
| `docs/ECOSYSTEM_REVIEW.md` | 生态查重 + 价值论证 |
| `docs/COMPARISON.md` | 与 LIS 硬编码 / Python 手写的对比 |
| `docs/CROSSCHECK.md` | 独立 Python 参考实现对拍 |
| `docs/CROSSCHECK_JS.md` | **CLI ↔ 浏览器端 JS 模块端到端对拍**（1,000 行 / 2,456 条全一致） |
| `docs/FUZZ_JS_API.md` | **JS 接口模糊测试 155,040 次**（抓到 2 个 JSON 转义 bug） |
| `docs/CPS_REAL_WORLD.md` | 真实人群的 CPS 暴露率（NHANES 5,896 人：危急值 0.47% / 临近 1.81%） |
| `docs/MONTE_CARLO.md` | RCV 假阳性率的蒙特卡洛验证（20 万次） |
| `docs/BIG_MC.md` | 1000 万次蒙特卡洛（4090 服务器） |
| `docs/NHANES_REAL_DATA.md` | 真实公开数据（NHANES）vs WS/T 404 区间 |
| `docs/HCV_SCREEN.md` | 第二份真实数据：UCI HCV 615 例筛查（抓到 kU/L 单位坑） |
| `docs/CKD_SCREEN.md` | 第三份真实数据：UCI CKD 400 例筛查（抓到 million/uL 单位坑） |
| `docs/LIVER_SCREEN.md` | 第四、五份：UCI BUPA 345 + ILPD 583 肝病筛查 |
| `docs/DATA_POLICY.md` | **数据准入标准 + 选择性吸收（已收 6 份 / 未选 7 个）** |
| `docs/CLOSED_LOOP.md` | 参考区间闭环：建(CLSI C28-A3) → 验(WS/T 402) → 用 |
| `docs/DELTA.md` | RCV / Δ差异检查（公式、CVi 表） |
| `docs/CPS.md` | **CPS 危急值临近评分（原创组合模型）** |
| `docs/RELEASE_NOTES_0.9.0.md` | v0.9.0 发布说明 |
| `docs/BENCH.md` | 性能基准（6 条路径实测） |
| `docs/BUGS_FOUND.md` | 验证过程发现的真实问题（27 条 + 2026-12-29 新修 6 类 + 2026-12-30 新修 10 类 = 43 条，含回归测试） |
| `docs/AI_USAGE.md` | AI 做了什么、人做了什么、怎么验证 |
| `docs/ACCEPTANCE.md` | 验收自查报告（硬性项 10/10、加分项、数据） |
| `docs/CDL_API.md` | CDL 层（临床决策阈值）—— MoonBit 产品化 |
| `docs/CDL_VS_RI.md` | 临床决策阈值（CDL）vs 参考区间（RI）——「异常」≠「得病」 |
| `docs/CLEAN_V2.md` | 清洗包 v2：稳健异常值检测（MAD/Tukey）+ 缺失值插补（含多重插补） |
| `docs/COOCCURRENCE.md` | 新算法：异常共现贝叶斯（Co-occurrence Bayes） |
| `docs/EVIDENCE.md` | EVIDENCE：16 条可复现证据（评审要的「凭什么信」） |
| `docs/HARRELL_DAVIS.md` | Harrell-Davis 分位数估计 —— 比「直接取次序统计量」更平滑 |
| `docs/HD_VS_ORDER.md` | Harrell-Davis vs 次序统计量 —— GPU 验证（结论：HD 不是万灵药） |
| `docs/II.md` | 个体性指数（Index of Individuality, II）—— 群体参考区间对个体监测有用吗？ |
| `docs/INDIRECT_REFINER.md` | 间接法参考区间（refineR 思想）——「用常规数据估参考区间」 |
| `docs/LMS_CONTINUOUS.md` | 连续 LMS 曲线（L(t)M(t)S(t)，GAMLSS 完整形态）—— GPU |
| `docs/LMS_METHOD.md` | 站在巨人的肩膀上：LMS 法（Cole 1992）—— 修掉「正态 BPRI 负下限」 |
| `docs/MC_CLEAN.md` | 三线架构：通用（mc）× 清洗（clean）× 医疗（labguard） |
| `docs/METHODS_OVERVIEW.md` | 方法学总览（15 块）—— 一页看懂 labguard 做了什么 |
| `docs/MULTIPLE_TESTING.md` | 多重检验：查 10 项化验，「至少 1 项异常」的概率是多少？ |
| `docs/MVREF.md` | 多变量参考区域（multivariate reference region）—— Mahalanobis + χ² |
| `docs/POSITIONING.md` | 定位：labguard 是什么、不是什么（POSITIONING） |
| `docs/POST_TEMPLATES.md` | 社区帖文案（v3：数字最新 + 在线 demo + PR #19） |
| `docs/QUALITY_TOOLS.md` | 检验质量工具：六西格玛 Σ + Bland-Altman 一致性 |
| `docs/RCV_UNCERTAINTY.md` | 不确定度感知的 RCV（uncertainty-aware RCV）—— 新算法 |
| `docs/REF_CI.md` | 参考限的 90% 置信区间（二项秩法）—— CLSI EP28-A3c 要求报告 |
| `docs/RELEASE_NOTES_0.11.0.md` | labguard v0.11.0 发布说明 |
| `docs/RELEASE_NOTES_0.12.0.md` | labguard v0.12.0 发布说明 |
| `docs/RELEASE_NOTES_0.14.2.md` | labguard **v0.14.2 发布说明**（脚本缺陷修复：置换检验种子 + numpy 回退补 argpartition） |
| `docs/RELEASE_NOTES_0.14.1.md` | labguard **v0.14.1 发布说明**（0.14.0 发布后的文档口径修正；库 API 无变化） |
| `docs/RELEASE_NOTES_0.14.0.md` | labguard **v0.14.0 发布说明**（文档/脚本/验证扩量；库 API 无变化） |
| `docs/RELEASE_NOTES_0.13.0.md` | labguard **v0.13.0 发布说明**（含 12-31 两轮正确性修复） |
| `docs/RESEARCH_BPRI_AGE.md` | 科研报告：贝叶斯个体化参考区间（BPRI）+ 年龄连续参考区间 |
| `docs/SAMPLE_SIZE.md` | 参考区间「样本量要多少」—— GPU 实验（NHANES 26,673 人当总体） |
| `docs/THRESHOLD_EVAL.md` | 阈值评价：Youden 指数 + 决策曲线分析（DCA） |
| `docs/TRANSFERENCE.md` | 参考区间的「转应用验证」—— CLSI EP28-A3c 的 20 人规则 |

## 可复现命令（一行一个）

```bash
moon check --deny-warn                                    # 零警告
moon test --deny-warn --target all                        # 450 测试 × 4 后端
moon run cmd/main -- check examples/case_demo.txt --ref --age 62 --sex M   # 综合病例
moon run cmd/main -- rules-src                            # 42 条规则 + 出处
python scripts/boundary_scan.py                           # 59 阈值 × 4 偏移，0 mismatch
python scripts/unit_scan.py                               # 全角/单位/BUN 31 条，31/31
python scripts/cli_acceptance.py                          # CLI 退出码 / audit 单位 / 选项顺序 13 项
moon run cmd/main -- validate 血清钾 30 M <20 个值...>    # WS/T 402 验证
python scripts/cross_check.py 10000                       # 对拍 10000 组
python scripts/threshold_grid_full.py                     # 22 条规则阈值网格（NHANES，需先下载数据）
python scripts/perm_pvalue_gpu.py                         # 置换检验 p 值（需先下载数据；无 GPU 自动回退 numpy）
moon bench --target native -p CAlM123451/labguard/labguard  # 基准
moon coverage analyze && moon coverage report -f summary -p CAlM123451/labguard/labguard
```
