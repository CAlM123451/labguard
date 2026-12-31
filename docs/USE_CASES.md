# 真实使用案例（USE CASES）

> 三个场景，每条都是**可复制粘贴**的命令 + **真实输出**（用本仓库 `examples/` 跑出来的）。
> 没有「示例为说明用途虚构」——所有输出都能复现。

---

## 场景 1：教学 / 实习 —— 一份检验单，30 秒标出高低与危急值

**谁用**：临床医学实习生 / 带教老师。**做什么**：把 LIS 抄出来的检验单粘成 4 列文本，跑一遍。

```bash
moon run cmd/main -- check examples/sample.txt
```

**真实输出**（节选）：

```
共 9 项：正常 1，偏高 4，偏低 2，无法判定 2
  血钾 6.8 mmol/L  [3.5-5.5]  高↑（高于参考范围 3.5-5.5）
  血糖 500 mg/dL  [70-99]  高↑（高于参考范围 70-99）
  C反应蛋白 待复查 mg/L  [0-10]  无法判定
  血钾 2.5 g/dL  [3.5-5.5]  低↓（低于参考范围 3.5-5.5）

危急值 4 项：
  ! 血钾：血钾 6.8 mmol/L —— 高于 6.0 mmol/L
  ! 血糖：血糖 500 mg/dL —— 换算为 27.75 mmol/L，高于 22.2 mmol/L
  ! 肌钙蛋白：肌钙蛋白I 0.6 ng/mL —— 超参考上限 15 倍
  ! 肌酐：肌酐 850 μmol/L —— 高于 707 μmol/L

需核实 2 项：
  ? 肌钙蛋白 缺少可解析的参考上限，请补充参考范围后核实危急值
  ? 单位「g/dL」与血钾不匹配，请核实后判定危急值
```

**教学点**：`待复查` 不瞎判 → 「无法判定」；`g/dL` 不是血钾的单位 → 「需核实」而不是硬算；
`500 mg/dL` 被换算成 `27.75 mmol/L` 才判危急值（换算过程写在原因里）。

---

## 场景 2：科室规则评审 —— 看每条阈值「依据什么」+ 查国标参考区间

**谁用**：检验科 / 医务科 做「危急值规则本地化评审」。**做什么**：看规则出处、按本院人群查国标区间。

```bash
# ① 42 条规则 + 每条出处（评审时逐条核对）
moon run cmd/main -- rules-src

# ② 按年龄/性别查 WS/T 404/780 参考区间
moon run cmd/main -- interval 肌酐 17 F
# → 血清肌酐：39 ~ 76 μmol/L  适用：F，16~18 岁  来源：WS/T 780-2021

moon run cmd/main -- interval ALT 30 M
# → 丙氨酸氨基转移酶：9 ~ 50 U/L  适用：M，18~130 岁  来源：WS/T 404.1-2012
```

**真实输出**（`rules-src` 节选）：

```
potassium	血钾	<3.0 或 >6.0 mmol/L	《重庆市临床检验危急值管理共识》(2018) 参考表：≤2.8 或 ≥6.0 mmol/L；本院可本地化
lactate	乳酸	>4.0 mmol/L	《重庆市临床检验危急值管理共识》(2018)/常用参考：>4.0 mmol/L（乳酸酸中毒）
alt	谷丙转氨酶	≥1000 U/L	《2023 检验科危急值速查表》（好医师/论坛报汇总）：谷丙转氨酶 ALT ≥1000 U/L
```

**评审怎么用**：若本院阈值不同 → **改 `critical.mbt` 的 `check` 一处**（或扩展 `CriticalRule` 数据），
测试与报告自动复用；**不用改判定/报告逻辑**。

---

## 场景 3：脚本批处理 —— JSON 给下游 / Markdown 贴病历讨论 / 退出码做告警

**谁用**：想把判定接进脚本的开发者。**做什么**：三种输出 + 退出码。

```bash
# ① JSON（jq 可读）
moon run cmd/main -- check examples/sample.txt --json | head -20

# ② Markdown（直接粘病历讨论/周报）
moon run cmd/main -- check examples/sample.txt --md

# ③ 退出码：有危急值 → 2（CI/脚本可据此告警）；无 → 0；读文件失败 → 1
moon run cmd/main -- check examples/sample.txt > /dev/null; echo $?   # 2
```

**真实输出**（`--md` 节选）：

```
# 检验结果判定报告

| 项目 | 结果 | 单位 | 参考范围 | 判定 |
| --- | --- | --- | --- | --- |
| 血钾 | 6.8 | mmol/L | 3.5-5.5 | 高↑ |
| 血钠 | 140 | mmol/L | 137-147 | 正常 |

## 危急值（4）

- **血钾**：血钾 6.8 mmol/L —— 高于 6.0 mmol/L
```

**脚本怎么用**：

```bash
# 批量跑一个目录，只打印「有危急值」的文件名
for f in *.txt; do
  moon run cmd/main -- check "$f" > /dev/null
  [ $? -eq 2 ] && echo "⚠ $f 有危急值"
done
```

---

## 场景 4（附加）：连续结果 —— 「这次 vs 上次」变了吗？（RCV）

```bash
moon run cmd/main -- delta 血钾 4.0 4.5
# → 变化 12.5%，RCV 14.41% → 不显著（在生理波动 + 分析误差内）

moon run cmd/main -- delta 肌酐 80 100
# → 变化 25%，RCV 17.27% → 显著（值得关注）
```

**谁用**：复查对比（符合同一个人两次结果）；**不是**比大小，而是把「分析变异 + 个体内生物变异」建模。

---

## 场景 5（附加）：建 → 验 → 用（本院参考区间闭环）

```bash
# ① 建：CLSI C28-A3（≥120 名参考个体，非参数 2.5–97.5%）
python scripts/ref_interval_ref.py examples/reference_sample_synthetic.csv --col potassium_mmol_L

# ② 验：WS/T 402（20 名 ≤2 或 >20 名 ≤10%）
moon run cmd/main -- validate 血清钾 30 M --file examples/reference_sample_synthetic.csv
# → 样本 140 个，超出 4 个，2.86% ≤ 10% → 通过

# ③ 用：国标区间自动补全 + 判定 + 派生
moon run cmd/main -- check examples/case_demo.txt --ref --age 62 --sex M
# → 危急值 2 项（血钾 6.3、乳酸 4.6）+ eGFR 34.85 G3b 等 4 个派生
```

---

## 场景 6（附加）：CKD 三件套（2026-12-30 新增）——胱抑素 C / 联合 eGFR / 白蛋白尿分级 / CGA 风险

```bash
# ① 只有胱抑素 C（无肌酐）也能估 eGFR（CKD-EPI 2021 cys 式）
moon run cmd/main -- calc egfr_cys 0.8 40 F
# → eGFR（胱抑素C） = 105.59 mL/min/1.73m²；分期：G1

# ② 肌酐 + 胱抑素 C 联合式（最准的一式）
moon run cmd/main -- calc egfr_crcys 80 0.8 40 M
# → eGFR（肌酐-胱抑素C） = 115.12 mL/min/1.73m²；分期：G1

# ③ 白蛋白尿分级 + KDIGO CGA 风险（eGFR × UACR 热图）
moon run cmd/main -- calc cga-risk 50 100
# → KDIGO CGA 风险 = 高危（eGFR 50；UACR 100 mg/g）

# ④ 在 check 里自动派生：给 --age/--sex 且输入含 胱抑素C → 报告末尾多一条 eGFR（联合式）
printf '肌酐 | 80 | μmol/L | 57-97\n胱抑素C | 0.8 | mg/L | 0-1.0\n' > /tmp/ckd.txt
moon run cmd/main -- check /tmp/ckd.txt --age 40 --sex M
```

**临床计算里配套的两个常用估算**：

```bash
moon run cmd/main -- calc ldl 5.2 1.1 1.7      # Friedewald LDL-C = 3.33 mmol/L（TG ≥4.5 不适用）
moon run cmd/main -- calc na-corrected 130 27.75  # 高血糖校正血钠 = 136.4 mmol/L（Katz 1973）
```

**配套单位/全角写法**（同一份报告里 EMR 常混入全角，已自动归一）：

```bash
printf '血钾 | ６.８ | ｍｍｏｌ／Ｌ | \n红细胞 | 5.0 | ×10^6/μL | \nBUN | 4.0 | mg/dL | \n' > /tmp/fw.txt
moon run cmd/main -- check /tmp/fw.txt
# → 危急值 1 项（血钾 6.8）；红细胞 ×10^6/μL = 5.0×10^12/L 不误报；BUN 4.0 mg/dL = 1.43 mmol/L 不误报
```
