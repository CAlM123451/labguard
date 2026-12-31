# Changelog

所有值得记录的变更都会写在这里。格式参考 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/)，版本号遵循 [语义化版本](https://semver.org/lang/zh-CN/)。

## [0.14.2] - 2026-12-31

> **脚本缺陷修复**——0.14.1 发布后做「发布 / 代码 / demo」复查时发现，库 API 零变化。

- `scripts/perm_pvalue_gpu.py` **随机种子未固定**：`main()` 创建的 `rng` 传给 `perm_test` 后没被使用（实际用 `cp.random` 全局状态）→ 每次运行 p 值可能不同。改为 `cp.random.seed(SEED + idx)`（每个分析物独立种子），JSON 记录 `seed` 字段。验证：同种子两次运行**完全一致**，换种子 p 值才变化。
- `scripts/_gpu_compat.py` **缺 `argpartition`**：`perm_pvalue_gpu.py` 用它做无放回抽样，但 shim 没提供 → **无 cupy 的机器直接崩**（与 EVIDENCE 第 16 条写的「CPU 回退」不符）。补上 `argpartition / partition / take_along_axis / put_along_axis / unique / bincount / dot / transpose / reshape / ravel / repeat / tile`。验证：numpy 回退下 17 个分析物跑通。
- 已发布的 `docs/perm_pvalue.json` **数值不受影响**（mean/Δ 由数据决定；p 值是 B=100,000 下的下界 1/100001）。本次未重跑覆盖（4090 显存被占 + SSH 5 分钟超时），已在发布说明里如实说明。
- 复查无问题项：git tag 指向、Release 链接（5/5 为 200）、兼容层行为 **21/21**、demo 页面 **0 异常 / 0 404**、450×4 后端、CLI 13/13、对拍 10000 组 0 差异。

## [0.14.1] - 2026-12-31

> **纯文档口径修正**——0.14.0 发布（21:47）之后发现 4 个文档文件里的数字/版本归属过期，本次补齐。
> **库 API 零变化**；与 0.14.0 的代码完全相同，只是文档更准确。

- `CITATION.cff`：abstract 里的「40 条危急值规则 / 三包 323 测试」→ **42 条 / 450 测试**（覆盖率 3460/3460、对拍 10000 组）。
- `docs/RULE_REFS.md`、`docs/ICD11_MAP.md`、`docs/ACCEPTANCE.md`：文献与 ICD-11 的补齐发生在 0.13.0 **之后**，原写「0.13.0 新增」→「**0.14.0 起新增**」。
- 版本号引用同步到 0.14.1（`moon.mod` / `CITATION.cff` / CLI `--version` / README 徽章 / demo 页脚 / ACCEPTANCE / POST_TEMPLATES）；文档数 78 → **79**。

## [0.14.0] - 2026-12-31

> **发版性质：库 API 零变化**（`labguard` 包只改了 `proximity.mbt` 的一行注释）。
> 全部改动集中在文档、脚本、验证证据与在线 demo；`moon add CAlM123451/labguard@0.14.0` 与 0.13.0 用法完全一致。

**本次发版要点**（明细见下方各日期小节）：

- GPU 脚本加 numpy 回退（无显卡也能复现）→ `scripts/_gpu_compat.py`
- 阈值网格 14 → 22 条规则（接 NHANES CBC）→ `docs/threshold_grid_full.json`
- 置换检验 p 值（B=100,000）→ `docs/perm_pvalue.json`，EVIDENCE 第 16 条
- 对拍 1000 → 10000 组；JS fuzz 33,040 → 155,040 次（0 失败）
- 在线 demo 改亮色主题；「无法判定」行写明原因
- 规则 → PubMed 文献补齐到 42/42；ICD-11 33/42
- `docs/ACCEPTANCE.md` 新增「官方 9 条验收标准 → 证据对照表」

## [历史条目] 0.2.0 – 0.13.0 及本次发版明细

> 本文件在 0.1.0 之后没有按版本拆段，历史条目按日期累积在此；其中 **2026-12-31 的各小节属于本次 0.14.0 发版**。

### Added（2026-12-31 GPU/CPU 扩量，EVIDENCE 16 条）

- **GPU 脚本可复现**：新增 `scripts/_gpu_compat.py`，20 个 `scripts/*_gpu.py` 改为「有 cupy 用 GPU、没有自动回退 numpy」；脚本开头打印 `backend: cupy|numpy`。实测 `threshold_grid_gpu` 的 GPU 与 numpy 结果**逐位相同（差 0）**，`cps_calibrate_gpu`（含随机数）最大差 0.0017（采样误差量级）。新增 `LABGUARD_OUT`（输出路径，防覆盖已发布证据）、`LABGUARD_B`（重抽样规模）、`LABGUARD_FORCE_NUMPY`（强制 CPU 路径）。说明见 `docs/GPU_USES.md` 第六节。
- **阈值网格 14 → 22 条规则**（`scripts/threshold_grid_full.py` + `docs/threshold_grid_full.json`）：接上 NHANES **CBC 血常规**文件（`download_nhanes.py` 同步补下载），覆盖 BIOPRO+CBC 两文件；比较符严格照 `labguard/critical.mbt` 的 `check`（`<`/`<=`/`>`/`>=`），因此 `总蛋白`/`白蛋白` 与旧表有 1 人量级差异。20 条无公开列的规则如实列出，不硬凑。旧表 `docs/threshold_grid_gpu.json` 保持不动。
- **置换检验 p 值**（`scripts/perm_pvalue_gpu.py` + `docs/perm_pvalue.json`）：NHANES 17 分析物 × 性别两样本置换检验，B=100,000（4090 上 74.6s），**17/17 全部 p < 1e-5**；文档如实写明「显著≠有意义」（n≈25k 时 0.016 mmol/L 的钙差也显著），同时指出差异最大的 CK/尿酸/肌酐与临床已知性别差异一致。EVIDENCE 新增第 16 条。
- `docs/ACCEPTANCE.md` 追加「2026-12-31 第三轮」小节；`docs/INDEX.md` 复现命令补两个新脚本。

### Changed（2026-12-31 验证规模扩量）

- 独立参考实现对拍 **1000 → 10000 组**（level 差异 0、危急值差异 0）。
- JS 接口模糊测试 **33,040 → 155,040 次**（结构化 100k + 怪异 40 + 随机字节 15k + audit 20k + proximity 20k），**0 失败**，最慢 8.16 ms；`docs/fuzz_js_api.json` 同步。
- 同步更新引用这些数字的文档：README / README.en / EVIDENCE / ACCEPTANCE / INDEX / FUZZ_JS_API / CROSSCHECK / BUGS_FOUND / COMPARISON / POST_TEMPLATES / SCENARIOS / demo 药丸；历史 RELEASE_NOTES 保持原样。

### Fixed（2026-12-31 demo 示例不再出现"无法判定"误解）

- demo 示例里的 `C反应蛋白 | 待复查 | mg/L | 0-10` 是**故意演示「不猜」**（「待复查」不是数字）的条目，容易被误解成「CRP 没收录 / 判不了」；现改为数值示例 `C反应蛋白 | 42 | mg/L | 0-6`（WS/T 404.9-2026 上限 6.0），CRP 照常判「高 ↑」。
- 无法判定的行在「依据」列不再是空白：`demo.mbt` 给出原因（`「待复查」不是数字 → 无法判定（不猜）` 或 `参考范围「见报告」无法解析 → 无法判定`）；输入框下方提示也加了说明：把值改成文字即可看到「无法判定 + 原因」。
- 同步重编 `demo/site/labguard_demo.js` 与 `docs/demo/`；说明：`examples/sample.txt` 与库的 `judge_item` 行为（不可解析 → `None`）不变，450 测试、fuzz 0 失败、CLI↔JS 对拍 0 差异。

### Changed（2026-12-31 demo 亮色主题）

- 在线 demo（`demo/site/index.html`，同步 `docs/demo/`）由深色主题改为**亮色主题**：白底卡片 + 浅灰蓝背景 + 青蓝渐变强调色；红/蓝/绿/琥珀/紫五类语义色均改为浅色底 + 深色字（对比度达 WCAG AA）；表格箭头斑马纹、textarea 浅底深字、toast 仍深色以保持可读。


### Added（2026-12-31 文献口径补齐到 42 条规则）

- **规则 → PubMed 文献**：`docs/RULE_REFS.md` 补齐到 **42/42**（新增第八批 12 条：sodium/glucose/ph/bicarbonate/fibrinogen/total_protein/albumin/urea/uric_acid/cholinesterase/triglyceride/anc；原先留空的 5 条用更精确检索词重查并人工审核入选，其中 `albumin` 弃用自动命中的兽医期刊、改选 JPEN 人类医学综述）。
- **危急值 → ICD-11**：`docs/ICD11_MAP.md` 补齐新增 12 条，**33/42** 有通用 stem 码，9 条如实留空（含查无通用码的白蛋白/胆碱酯酶/尿素）。
- `docs/rule_refs_pubmed.json`（42 条）、`docs/icd11_map.json`（42 条）、`scripts/rule_refs_lookup.py` 与 `scripts/icd11_map.py` 同步；`README.mbt.md` / `EVIDENCE` / `ACCEPTANCE` / `INDEX` / `SCENARIOS` / `USE_CASES` 等旧口径（25/30、24/30、35 条、30 条）→ 42 条。

### Fixed（2026-12-31 第二轮验收差距修复）

- `audit` / `check --audit` 共用 `normalize_interval_value`：先换算到国标单位再判定，保留原始条目用于展示；支持 BUN 专用口径与胆红素/无机磷/HCO₃⁻ 的 analyte→规则 ID 映射。
- `analyte_key` 复用 `name_key`，修复多单词名称只去除第一个空格的问题；补 `Blood Urea Nitrogen` 别名及不一致元数据保护测试。
- CLI 用法错误、参数错误、读文件错误统一退出 1；恢复批量改造中误命中的 LOINC 与共现正常输出，并用端到端测试锁定。
- 新增 `scripts/cli_acceptance.py` 13 项断言并接入 CI；pre-commit 对齐 fmt、`check --deny-warn`、native 测试；`.gitignore` 排除 Python 缓存。

### Added（2026-12-30 第十批）

- 临床计算新增 6 个 API：CKD-EPI 2021 胱抑素 C `ckd_epi_2021_cys`、肌酐-胱抑素 C 联合式 `ckd_epi_2021_cr_cys`、Friedewald LDL-C `ldl_friedewald`（TG≥4.5 不适用）、高血糖校正血钠 `corrected_sodium`（Katz 1973）、白蛋白尿分级 `albuminuria_category`（KDIGO A1/A2/A3）、CKD 预后风险 `kdigo_cga_risk`（KDIGO CGA 热图）。
- CLI `calc egfr_cys` / `egfr_crcys` / `ldl` / `na-corrected` / `cga-risk`；`derive_notes` 在有胱抑素 C 时自动多派生 eGFR（联合式或 cys 式）。
- `scripts/unit_scan.py`：单位/全角/BUN 口径扫描 31 条断言（A 全角 6 / B 红细胞单位 6 / C BUN 口径 6 / D 比值·经皮·粪便·易混名 13），结果 `docs/unit_scan.json`、文档 `docs/UNIT_SCAN.md`（EVIDENCE 第 15 条）。
- 边界扫描 v2 扩展：24 → **59 个阈值**（42 规则中 41 条阈值型，236 点，0 mismatch）；`scripts/boundary_scan.py` 与 `scripts/unit_scan.py` 均进 CI。
- 全角 ASCII / 上标数字统一归一化：`range.mbt` `to_halfwidth()`，`parse_number` / `normalize_range_text` / `unit_key` / `name_key` 入口统一；`unit_key` 支持上标 `⁰-⁹`、`¹²`。
- 测试 420 → **440**（4 后端全绿）；库包覆盖率 **2909/2909 = 100%**（三包 3372/3372）；有效行 15,691。

### Fixed（2026-12-30 第十批，BUGS_FOUND #34–#43）

- 红细胞 `×10^6/μL` / `10^6/μL` 被 ÷1e6 → 5.0 算成 0.000005 → 误报危急值；改为不换算（仅裸 `/μL` ÷1e6）。
- 全角写法（`６.８ ｍｍｏｌ／Ｌ`、`ｇ／Ｌ`、`％`、`ＡＬＴ`）漏判/需核实 → 入口统一全角→半角。
- `BUN` / `尿素氮` `mg/dL` 被按尿素 ÷6 → 4.0 mg/dL 算成 0.67 mmol/L 误报；改为按尿素氮 ÷2.8。
- 比值守卫补冒号（`乳酸：丙酮酸`、`白蛋白:球蛋白`）与「比」结尾（`白球比`，排除「百分比」）。
- 上标 ⁶ 未映射导致 `×10⁶/μL` 不识别；`¹²`（^1^2）也补进 rbc 单位表。
- 误报排除：经皮氧/二氧化碳分压（TcPO2/TcPCO2）、粪便/痰/有核红细胞/网织红细胞比容、血浆游离血红蛋白、G6PD、纤维蛋白原降解产物(FDP)、磷脂、大血小板数、丙酮酸。
- 漏报补齐：通用 `肌钙蛋白`、`血气酸碱度`/`动脉血酸碱度`、`血磷`、`N末端脑钠肽前体` 等 NT-proBNP 中文全名。

### Added（2026-12-29 第八/九批）

- 危急值规则 40 → **42 条**：甘油三酯 `≥11.3 mmol/L`、中性粒细胞绝对值 `ANC <0.5 ×10⁹/L`（均带 source + 别名 + 排除项 + 测试）。
- 临床计算新增 5 个 API：钙磷乘积 `calcium_phosphate_product`、HbA1c 换算 `hba1c_ngsp_to_ifcc` / `hba1c_ifcc_to_ngsp`、24h 尿蛋白 `urine_protein_24h` / `urine_protein_grade`；CLI `calc ca_p_product` / `hba1c-ifcc` / `urine-protein`。
- `rule_threshold` / `cvi_of_for` / `cvi_of` 收录 triglyceride、anc（CPS 临近评分支持）。
- 边界扫描 v2（`scripts/boundary_scan.py`）：24 阈值 × 4 偏移 = 96 点，脚本自动比对 `desc` 开闭语义，不一致退出码 1（0 mismatch）。
- 测试 396 → **420**；库包覆盖率 **2740/2740 = 100%**（三包 3203/3203）。

### Fixed（2026-12-29 复查，BUGS_FOUND #23–#33）

- 尿检误报：尿葡萄糖 / 尿白细胞 / 尿尿素 / 尿乳酸 / 尿 ALT 不再按血项判危急；24h尿酸 / 尿酸(24h尿) / 尿液尿酸 / 尿谷草转氨酶 补齐。
- 比值指标（名称含 `/` 或「比值」）一律不判危急（`is_ratio_name` 全局守卫）：乳酸/丙酮酸、白蛋白/球蛋白、总蛋白/白蛋白、谷草/谷丙、AST/ALT、尿素/肌酐、尿酸/肌酐。
- 易混名排除补漏：血红蛋白A2/HbH/胎儿/碳氧/高铁/硫化/电泳/MCHC、网织血小板/血小板生成素/抗体/聚集率/功能、白细胞酯酶/分类、红细胞生成素/叶酸；前清蛋白、糖化血清蛋白不误吃白蛋白。
- 别名补齐：清蛋白、甘油三脂、三酰甘油、氯离子、镁离子、中性粒细胞#、粒细胞#。
- 带连字符肌钙蛋白别名补全：`hs-cTnI` / `hs-TnI` / `hs-cTnT` / `hs-TnT`；规则 label 改为通用「肌钙蛋白」。
- 「≤」边界写成 `<` 的 3 条（红细胞压积 ≤20、红细胞 ≤2.0、PT ≤8）修成 `<=`；肌红蛋白 `μg/L` 换算方向修正（1 μg/L = 1 ng/mL）。
- NaN/Inf 守卫：calc / delta / proximity 共 39 个入口补 `is_finite`；`egfr_stage` / `acid_base_status` / `calcium_level` / `proximity_grade` / `sigma_qc_rule` / `urine_protein_grade` 对非有限值返回「无法判定」。

### Added（临床深度）

- `calc.mbt`：CKD-EPI 2021 eGFR（含 KDIGO 分期）、Payne 校正钙、阴离子间隙（含白蛋白校正）、血浆/有效渗透压与渗透压差。
- `interval.mbt`：中国参考区间表（WS/T 404.3/404.5/404.6/404.7/404.9-2026 + WS/T 780-2021），按年龄/性别查询，每条带标准号。
- `derived.mbt`：从检验条目自动派生 eGFR / 校正钙 / AG / 渗透压（缺项标「未计算：缺 X」）。
- 危急值规则 12 → 21 条（后扩充到 25 条，见下）（新增乳酸、血氨、总胆红素、肌酸激酶、淀粉酶、D-二聚体、纤维蛋白原、白细胞、APTT）；每条规则带 `source` 出处（`list_critical_rule_sources` / `labguard rules-src`）。
- `report.fill_ranges_from_standard`：按国标区间补全空参考范围。
- CLI：`calc` / `interval` / `rules-src` 子命令；`check` 支持 `--age` / `--sex` / `--ref`。
- 文档：`docs/CLINICAL.md`、`docs/ECOSYSTEM_REVIEW.md`、`docs/AI_USAGE.md`、`docs/ACCEPTANCE.md`。
- 参考区间扩到 15 个分析物（新增 WS/T 404.1/.2/.4/.8：ALT/AST/ALP/GGT/总蛋白/白蛋白/总胆红素/淀粉酶 + WS/T 780 儿童档）。
- 新增 A-a 梯度、PaO2/FiO2 氧合指数、酸碱状态、校正钙参考判定。
- CI 改用 `moon test --deny-warn`。
- 参考区间扩到 26 → **34 个分析物 / 70 条**：新增血气（pH/PaCO2/PaO2/HCO3/BE）、血糖/HbA1c、凝血（INR/APTT/PT/纤维蛋白原）、血清铁、前白蛋白/转铁蛋白/β2-微球蛋白。
- 新增 `hco3_from_ph_paco2`（Henderson-Hasselbalch）与 `standard_base_excess`（Siggaard-Andersen SBE）；`derive_notes` 自动派生 HCO3⁻ 与 SBE。
- CLI：`calc hco3` / `calc sbe`。
- 测试 101 → 108 → **137**（4 后端全绿）；库包行覆盖率 **96.2%**（977/1016，`moon coverage` 实测）。
- 新增 `labguard/bench_test.mbt`（@bench.T）+ `docs/BENCH.md`：native release 实测 41.5 ns（judge_value）~ 3.86 µs/条（analyze）。
- 新增 `derived_to_json` / `derived_to_text` / `derived_to_markdown` 与 `report_to_json_with_derived`；CLI 不再手工拼接 JSON（引号/反斜杠会正确转义）。
- 危急值规则 21 → **25 条**：新增离子钙（≤0.75/≥1.65）、碳酸氢盐 HCO3⁻（≤10/≥35）、血氯（≤80/≥120）、血镁（≤0.4/≥3.0）；每条带 source。
- 参考区间扩到 34 分析物 / 70 条（新增 WS/T 404.6 血清铁、404.9-2026 前白蛋白/转铁蛋白/β2-微球蛋白）。
- 库包行覆盖率 97.0% → **100%**（1153/1153）：清理 7 处不可达防御分支（非凑测试）+ 补 3 个 mixed 行测试；测试 175 → 189。
- 危急值规则 25 → **30 条**：新增谷丙转氨酶(≥1000)、谷草转氨酶(≥1000)、降钙素原(≥10)、NT-proBNP(≥1000)、无机磷(≤0.3/≥2.58)，出处《2023 检验科危急值速查表》。
- 测试 163 → 175；库包覆盖率 96.2% → 97.5%。
- 新增 `docs/USE_CASES.md`（5 个真实使用场景）；README 加 8 个可运行库 API 示例。
- 新增 `docs/CLOSED_LOOP.md`（建→验→用 参考区间闭环）与 `scripts/bench_regression.py`（bench 回归阈值，CI ubuntu 改用）。
- `validate` 支持 `--file samples.csv`（从 CSV 读样本值）。
- 新增 **真实公开数据验证**：CDC/NCHS NHANES 2017-2018（公共领域）5896 行生化数据 vs WS/T 404 区间（`scripts/nhanes_analysis.py`、`docs/NHANES_REAL_DATA.md`、`examples/nhanes_2017_2018_lab.csv`）；钾 96.7% / 钙 97.6% / 胆红素 98.0%，肌酐 77.2% 印证「需 ID-MS 溯源 + 本地化」。
- 新增 **蒙特卡洛验证**（`scripts/rCV_monte_carlo.py` + `docs/MONTE_CARLO.md`）：RCV 假阳性率 Z=1.96≈5%、Z=1.65≈10%；CI（ubuntu）跑该脚本。
- 新增 **参考区间计算**（`scripts/ref_interval_ref.py`，CLSI C28-A3 非参数/参数法 + Tukey 异常值）+ `examples/reference_sample_synthetic.csv`（合成数据）。
- 危急值规则 30 → **35 条**：新增 总蛋白(≤30/≥100)、白蛋白(≤20/≥80)、尿素(≤1.1/≥28.6)、尿酸(≥900)、胆碱酯酶(≤2500)，出处《2023 检验科危急值速查表》。
- CPS 接入 check 报告（text/JSON/Markdown 三格式）；修 urea/uric_acid matches 的误排除 bug；修 bunmg/dl 归一化。
- 危急值规则 35 → **40 条**：肌红蛋白(≥500 ng/mL)、CK-MB(≥100 U/L)、红细胞压积(≤20/≥60%)、红细胞(≤2.0/≥6.6×10¹²/L)、凝血酶原时间(≤8/≥30 s)，出处《2023 检验科危急值速查表》。
- 新增 POSITIONING.md（定位）；README 顶部「一句话定位 + audit 示例」+ demo 截图。
- **CPS 公式修正**（`scripts/cps_validate.py` 1e7 模拟驱动）：旧版误用「连续监测反射原理 2·Φ̄(RD/√k)」偏高一倍 → 改为「k 次离散复查独立」`P = 1−(1−Φ̄(RD))^k`；RD=0 特判 P=1；测试/文档同步（5.5→6.0: 3.19%/6.27%/12.15%；5.9→6.0: 36.48%）。
- **UCI HCV 615 例筛查**（`scripts/hcv_screen.py`）：**CHE 单位为 kU/L**（错按 U/L → 615/615 全命中，修后 14）；`units` 加 kU/L→U/L；`docs/HCV_SCREEN.md`。
- **PRI 覆盖率验证**（`scripts/pri_validate.py`，1e6 模拟）：PRI 覆盖 ≈95.01%；群体区间对 sp=4.0 为 99.5%、sp=5.0 为 89.0%（差 10pp → 个体化意义）；加入 CI。
- **PRI + TrendScore**（`personal.mbt`）：individualized reference interval（均值±Z·√(CVi²+CVa²)·均值）、EWMA 设定点、pri_verdict；Mann-Kendall 趋势分 0~100；CLI `pri`/`trend`；`docs/PRI_TREND.md`。
- **LIS 导入**（`lis_import.mbt`）：HL7 v2 ORU / CSV 导出 → LabItem；LOINC→中文名 43 码；CLI `import`；`docs/LIS_IMPORT.md`。
- **NHANES 17 分析物 bootstrap + WS/T 402 演示**；**1e7 CPS 验证**（4090）；**对照文献**（NEWS/Δ检查，5 篇）。
- **↑↓ 标记补齐**：JSON items 加 `arrow` 字段（↑/↓/空/?）· `item_arrow(j)` 函数 · demo 判定列显示箭头。
- **report_to_slip**（化验单样式：项目/结果/单位/参考范围/标记，`!!` 危急值、`↑↓`、`?`）+ CLI `--slip`。
- **check --audit**：5 列输入（仪器判定）→ 判定（按国标区间）+ 复核 一次输出；demo 页面加 audit 区块（`labguard_audit` 导出）。
- **audit 复核模式**（`audit.mbt`）：仪器判定（↑↓/正常/空） vs 国标判定 逐条对照；`labguard audit <文件> <年龄> <M|F>`；**抓「仪器正常、国标高」**。
- **diff 区间差异**（interval.mbt）：国标 vs 本院 区间 → 异常计数差；`labguard diff`。
- docs/SCENARIOS.md：LIS/仪器 vs labguard 的分工 + 5 场景 + 推陈出新表。
- **CPS 危急值临近评分**（原创组合模型）：`proximity.mbt`（fluctuation_scale / proximity_steps / crossing_probability（反射原理）/ proximity_grade / proximity_assess）+ CLI `proximity` + `docs/CPS.md`。
- 新增 `CITATION.cff`、`docs/RELEASE_NOTES_0.9.0.md`、仓库 topics（moonbit/clinical/laboratory/reference-range/critical-value/ws-t-404/egfr/rcv）。
- **参考区间原始文献**（B）：`scripts/ref_interval_lit.py` → `docs/REF_INTERVAL_LIT.md`（12 篇，含 WS/T 402 验证 29729142、CALIPER 29017389）。
- **每周文献刷新**（E）：`scripts/weekly_lit_refresh.py` + `.github/workflows/weekly_lit.yml`（cron 周一 03:00 UTC）+ `docs/lit_refresh_log.md`（只记变化）。
- **LOINC 校验**：`scripts/loinc_verify.py` 用 LOINC 公开 API 校验 34 码 → 修正 5 个错码（amylase 1798-8 / prealbumin 14338-8 / transferrin 3034-6 / β2MG 83078-6 / BE 19235-1），34/34 通过；`docs/LOINC_VERIFY.md`。
- **规则→文献**：`scripts/rule_refs_lookup.py`（NCBI E-utilities，key 仓库外）+ `docs/RULE_REFS.md`（人工审核：25/30 入选、5 条留空）。
- **ICD-11 映射**：`scripts/icd11_map.py` + `docs/ICD11_MAP.md`（24/30 通用 stem 码，6 条留空）。
- **A/B/C 大规模计算**：`scripts/rcv_heatmap.py`（50×50 热图）、`scripts/bootstrap_big.py`（10,000 次）、`scripts/false_positive_screen.py`（NHANES 148,061 条筛查 → 危急值 0.088%）；`docs/SCREENING.md`。
- `pubmed_lookup.py` 支持 `~/.labguard_ncbi_key`（key 不入库）。
- **LOINC 映射**：IntervalRow 加 `loinc` 字段，34 分析物全覆盖；`loinc_of` / `analyte_of_loinc` / `list_loinc` + CLI `loinc`。
- **PubMed 出处**：`scripts/pubmed_lookup.py`（E-utilities）+ `docs/REF_SOURCES.md` + `docs/pubmed_sources.json`。
- **1000 万次蒙特卡洛（4090 服务器）**：`scripts/big_monte_carlo.py` + `docs/BIG_MC.md` + `docs/big_mc_result.json`；抓出并修复 `delta_check` 分母问题（改用中点判据）。
- **NHANES 多周期 2011-2018（26,673 行）+ bootstrap 1000 次 CI**：`scripts/nhanes_multi_cycle.py` + `scripts/download_nhanes.py`。
- 区间状态标注 `interval_status` / `interval_status_counts`（现行国标 / 2026 新国标 / 指南参考）。
- RCV 进阶：`bayesian_rcv_probability`（尾部概率）、`anion_gap_with_uncertainty` / `osmolarity_with_uncertainty`（误差传播）、`rcv_sensitivity`（CVi 敏感性）；CLI `delta --prob`。引用更正：Harris & Yasaka **1983** Clin Chem 29:25-30。
- 新增 **RCV / Δ差异检查**（`delta.mbt`）：`rcv_percent`（√2·Z·√(CVa²+CVi²)）、`delta_check`、`cvi_of`（16 项目 CVi 近似值）+ CLI `delta`；`docs/DELTA.md`。
- 新增 `docs/COMPARISON.md`（vs LIS/Python 对照）与 `docs/INDEX.md`（评审阅读路径）。
- 新增 `docs/BUGS_FOUND.md`（验证发现的真实问题清单：6 个功能缺陷 + 2 个对拍脚本 bug + 3 处文档过期）；CI 加 `moon bench` smoke（ubuntu）。
- 新增 `scripts/cross_check.py`（独立 Python 参考实现对拍）与 `docs/CROSSCHECK.md`：随机 1000 组 0 差异；CI（ubuntu）跑 200 组。
- 修复：危急值名称匹配补充国标用词「血清钾 / 血清钠 / 血清钙 / 血清氨 / 钾离子 / 钠离子」（此前「血清钾 6.3」不会命中危急值）。
- 新增 `docs/ARCHITECTURE.md` 与 `examples/case_demo.txt`（62 岁男综合病例）。
- 新增 **WS/T 402-2012 参考区间验证**：`validate_interval` / `validate_interval_by_name`（20 名 ≤2 个 / >20 名 ≤10%）与 CLI `validate`。
- 全角等号 `＝` 归一化（`＜＝5.0` 可解析）；CI 增加 `moon info` 接口基线 diff 与覆盖率 summary。
- **在线 demo 重做 UI**（`demo/site/index.html`，同步 `docs/demo/`）：深色主题 + 渐变强调色、4 张统计卡（共/危急值/需核实/CPS 临近）、分类告警区、CPS 概率进度条、结果/复核分栏、Ctrl+Enter 判定、toast 提示；手机端单列自适应。（**0.14.0 起改为亮色主题**，见上）
- **修复 JSON 转义 2 个 bug**（`demo/demo.mbt` 的 `escape`/`hex2`）：① U+0000–U+001F 控制字符未转义 → `JSON.parse` 抛 `Bad control character`；② `\u00XX` 在 hi==lo 时只输出一位 → `Bad Unicode escape`。
- 新增 **JS 接口模糊测试** `scripts/fuzz_js_api.mjs`：33,074 次调用（结构化 20k + 怪异输入 + 随机字节 3k + audit 5k + proximity 5k）→ **0 失败**，最慢 7.07 ms（`docs/FUZZ_JS_API.md`、`docs/fuzz_js_api.json`）。
- 新增 **CLI ↔ JS 端到端对拍** `scripts/cross_check_js.py` + `scripts/run_demo_bridge.mjs`：1,000 行 / **2,456 条全一致**（`docs/CROSSCHECK_JS.md`、`docs/cross_check_js.json`）。
- 新增 **真实人群 CPS 暴露率实验** `scripts/cps_real_world.mjs`：NHANES 5,896 人 → 危急值 28（0.47%）、CPS 临近 107（1.81%）、90% 来自血钾（`docs/CPS_REAL_WORLD.md`、`docs/cps_real_world.json`）。


### Published

- 发布到 mooncakes.io：`CAlM123451/labguard@0.1.0`（`moon add CAlM123451/labguard`）

### Added

- 危急值规则 12 条：新增动脉血气 `ph`（<7.20 或 >7.60）、`paco2`（<20 或 >70 mmHg）、`pao2`（<40 mmHg）与 `calcium`（<1.5 或 >3.5 mmol/L），见 Issue #2。
- 单位换算：PaCO2 / PaO2 支持 `kPa → mmHg`（× 7.50062）；血钙支持 `mg/dL → mmol/L`（÷ 4.008）与 `mEq/L → mmol/L`（÷ 2.0）。
- 示例 `examples/sample_bloodgas.txt`。

### Changed

- `parse_number` 支持千分位逗号（`1,200` → `1200`）并提升为 pub API。
- CLI：发现危急值时退出码 **2**（脚本/CI 可据此告警）；新增 `--version`。
- 测试 45 → 51：新增 pH / PaCO2 / PaO2 / 血钙的边界、换算、别名、排除项与「单位不匹配需核实」断言。

## [0.1.0] - 2026-12-25

### Added

- 参考范围解析 `parse_range`：支持 `3.5-5.5`、`3.5~5.5`、`3.5—5.5`、`<5.0`、`<=5.0`、`≤5.0`、`>1.0`、`>=1.0`、`≥1.0` 与负数区间（`-1.0-2.0`、`-5--1`），并归一化全角符号与空白。
- 判定 `judge_value` / `judge_item`：给出 `LowN` / `NormalN` / `HighN` 等级与可复核的依据文本；数值或范围无法解析时返回 `None`（「无法判定」）。
- 危急值规则 8 条：血钾、血钠、血糖、肌钙蛋白I、INR、血红蛋白、血小板、肌酐；名称匹配含别名与排除项（尿钾、糖化血红蛋白、肌酐清除率）。
- 单位换算 `convert_to_standard`：mg/dL、g/dL、ng/L、pg/mL、/uL 等换算到规则标准单位，换算后命中会在原因中标注 `换算为 …`。
- 安全降级：单位不匹配、肌钙蛋白I 缺少参考上限时输出「需核实」提示，不误报。
- 报告：`analyze` 汇总计数，`report_to_text` / `report_to_json` / `report_to_markdown` 三种输出（CLI 对应 `--json` / `--md`）。
- 输入解析 `parse_items`：`|`、Tab、逗号分隔，支持 `#` 注释、空行、缺列补空与 BOM 去除。
- CLI：`labguard check <file> [--json]`、`labguard rules`、`labguard --help`。
- 示例数据 `examples/sample.txt` 与期望输出（`expected_text.txt` / `expected_json.json`）。
- 测试 41 个，wasm / wasm-gc / js / native 四个后端全部通过；GitHub Actions 在 ubuntu / macos / windows 上校验 fmt、`check --deny-warn`、test（debug 与 release）。
