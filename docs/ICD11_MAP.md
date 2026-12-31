# 危急值 → WHO ICD-11 编码（参考映射）

> 来源：WHO ICD-11 临床表 API（clinicaltables.nlm.nih.gov，免费、无需 key）；`scripts/icd11_map.py`。
> **用途**：给「危急值可能对应的临床状况」一个标准编码（教学/报告附注），**不是诊断**。
> 自动检索 top 候选**已人工审核**：**33/42** 条有通用 stem 码，**9 条留空**（不硬凑）。

| 规则 | 对应临床状况（说明） | ICD-11 码 | 标题 |
|---|---|---|---|
| potassium | 高钾血症（危急值 >6.0 对应） | `5C76` | Hyperkalaemia |
| sodium | 低钠血症（危急值 <120 对应） | `5C72` | Hypo-osmolality or hyponatraemia |
| glucose | 低血糖（危急值 <2.8 对应） | `5A41` | Hypoglycaemia without associated diabetes |
| troponin | 急性心肌梗死（肌钙蛋白升高） | `BA41` | Acute myocardial infarction |
| inr | 出血（INR>3.0 风险） | `5B59` | Vitamin K deficiency |
| hemoglobin | 贫血（Hb<60 对应） | `3A00` | Iron deficiency anaemia |
| platelet | 血小板减少（PLT<30 对应） | `3B64` | Thrombocytopenia |
| creatinine | 急性肾损伤（肌酐>707 对应） | `-` | （未找到合适通用码，留空） |
| ph | 酸中毒（pH<7.20 对应） | `5C73` | Acidosis |
| paco2 | 高碳酸血症（PaCO2>70 对应） | `CB41.0` | Acute respiratory failure |
| pao2 | 低氧血症（PaO2<40 对应） | `CB41` | Respiratory failure |
| calcium | 高钙血症（血钙>3.5 对应） | `5B91.0` | Hypercalcaemia |
| lactate | 乳酸酸中毒（乳酸>4.0 对应） | `5A22.1` | Diabetic lactic acidosis |
| ammonia | 肝性脑病（血氨>100 对应） | `DB99.5` | Hepatic encephalopathy |
| bilirubin | 新生儿黄疸（胆红素>342 对应） | `KA87` | Neonatal hyperbilirubinaemia |
| ck | 横纹肌溶解（CK>1000 对应） | `8C84` | Secondary rhabdomyolysis |
| amylase | 急性胰腺炎（淀粉酶>1000 对应） | `DC31` | Acute pancreatitis |
| d_dimer | 肺栓塞（D-二聚体>10 对应） | `BA60.5` | Pulmonary embolism |
| fibrinogen | DIC（纤维蛋白原<0.8 对应） | `3B20` | Disseminated intravascular coagulation |
| wbc | 白细胞增多（WBC>30 对应） | `-` | （未找到合适通用码，留空） |
| aptt | 凝血病（APTT>150 对应） | `5B59` | Vitamin K deficiency |
| ionized_calcium | 低钙血症（离子钙≤0.75 对应） | `5B5K.1` | Calcium deficiency |
| bicarbonate | 代谢性酸中毒（HCO3<10 对应） | `5C73.2` | Anion gap metabolic acidosis |
| chloride | 高氯血症（血氯≥120 对应） | `-` | （未找到合适通用码，留空） |
| magnesium | 低镁血症（血镁≤0.4 对应） | `5C64.41` | Hypomagnesaemia |
| alt | 急性肝损伤（ALT≥1000 对应） | `-` | （未找到合适通用码，留空） |
| ast | 急性肝损伤（AST≥1000 对应） | `-` | （未找到合适通用码，留空） |
| procalcitonin | 脓毒症（PCT≥10 对应） | `1G40` | Sepsis without septic shock |
| nt_probnp | 心力衰竭（NT-proBNP≥1000 对应） | `BD10` | Congestive heart failure |
| phosphorus | 低磷血症（无机磷≤0.3 对应） | `-` | （未找到合适通用码，留空） |
| total_protein | 总蛋白降低/蛋白缺乏（TP ≤30 对应） | `5B71` | Protein deficiency |
| albumin | 低白蛋白血症（ALB ≤20 对应） | `-` | （未找到合适通用码，留空） |
| urea | 尿毒症/氮质血症（ urea ≥28.6 对应） | `-` | （未找到合适通用码，留空） |
| uric_acid | 肿瘤溶解综合征（尿酸 ≥900 对应） | `5D01` | Tumour lysis syndrome |
| cholinesterase | 有机磷中毒（胆碱酯酶 ≤2500 对应） | `-` | （未找到合适通用码，留空） |
| triglyceride | 高甘油三酯血症（TG ≥11.3 对应） | `5C80.1` | Hypertriglyceridaemia |
| anc | 中性粒细胞减少（ANC <0.5 对应） | `4B00` | Disorders of neutrophil number |
| myoglobin | 横纹肌溶解（肌红蛋白升高） | `8C84` | Secondary rhabdomyolysis |
| ckmb | 急性心肌梗死（CK-MB 升高） | `BA41` | Acute myocardial infarction |
| hematocrit | 贫血（HCT <20% 对应） | `3A00` | Iron deficiency anaemia |
| rbc | 贫血（RBC ≤2.0 对应） | `3A00` | Iron deficiency anaemia |
| pt | 凝血因子缺乏/维生素K缺乏（PT 延长） | `5B59` | Vitamin K deficiency |

## 说明
- ICD-11 是**疾病分类**，不是「危急值阈值表」—— 这里只给危急值对应的**临床状况**一个标准码；
- 自动检索匹配度有限（需英式拼写 `hyperkalaemia`/`anaemia`/`hypertriglyceridaemia`；部分词无通用 stem 码）→ 表中如实标 `-`；
- 阈值仍以 `rules-src` 的 `source` 为准；**本映射不参与任何判定逻辑**。
- 0.14.0 新增的 12 条里，`albumin`（低白蛋白血症）与 `cholinesterase`（有机磷中毒）在 WHO 临床表 API 中查不到通用 stem 码，如实留空；`urea` 只查到 `MF53 Extrarenal uraemia`（肾外性尿毒症，太窄）→ 留空。
