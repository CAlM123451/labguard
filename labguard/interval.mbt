// 中国人群参考区间数据表（WS/T 404 系列 + WS/T 780-2021）。
//
// 设计目标：不是让用户手填「参考范围」，而是**按年龄/性别自动给出中国标准的参考区间**。
// 这是本库相对通用「参考区间解析器」的核心增量：数据来自国家卫生行业标准，
// 每一条记录都带标准号（source），可追溯到原文。
//
// 数据来源：
//   - WS/T 404.3-2012 血清钾、钠、氯（成人，不分性别：K 3.5~5.3，Na 137~147，Cl 99~110）
//   - WS/T 404.5-2015 血清尿素、肌酐（成人 20~79 岁，按性别 × 年龄 60 岁分界）
//   - WS/T 404.6-2015 总钙、无机磷、镁、铁
//   - WS/T 404.7-2015 乳酸脱氢酶、肌酸激酶
//   - WS/T 404.8-2015 血清淀粉酶
//   - WS/T 404.9-2026 CRP（≤6.0 mg/L）
//   - WS/T 780-2021 儿童（28 天~18 岁）参考区间

///|
/// 一条参考区间记录：适用人群（年龄区间 [age_min, age_max)，性别）→ 参考区间。
#derive(Debug, Eq)
pub(all) struct IntervalRow {
  analyte : String // 项目标识（小写，如 "potassium"）
  label : String // 中文名（如 "血清钾"）
  unit : String // 标准单位
  low : Double // 参考下限
  high : Double // 参考上限
  age_min : Double // 含（岁）
  age_max : Double // 不含（岁）
  sex : String // "M" / "F" / "any"
  source : String // 标准号
  loinc : String // LOINC 码（如 "2823-3"；"-" 表示未收录/不适用）
}

///|
/// 全部参考区间表（成人 + 儿童），按「项目 → 年龄/性别」查询。
fn interval_table() -> Array[IntervalRow] {
  [
    // ===== 血清钾 WS/T 404.3-2012（成人）+ WS/T 780-2021（儿童，按年龄）=====
    {
      analyte: "potassium",
      label: "血清钾",
      unit: "mmol/L",
      low: 3.5,
      high: 5.3,
      age_min: 18.0,
      age_max: 130.0,
      sex: "any",
      source: "WS/T 404.3-2012",
      loinc: "2823-3",
    },
    {
      analyte: "potassium",
      label: "血清钾",
      unit: "mmol/L",
      low: 3.5,
      high: 4.9,
      age_min: 16.0,
      age_max: 18.0,
      sex: "any",
      source: "WS/T 780-2021",
      loinc: "2823-3",
    },
    {
      analyte: "potassium",
      label: "血清钾",
      unit: "mmol/L",
      low: 3.7,
      high: 5.2,
      age_min: 3.0,
      age_max: 16.0,
      sex: "any",
      source: "WS/T 780-2021",
      loinc: "2823-3",
    },
    {
      analyte: "potassium",
      label: "血清钾",
      unit: "mmol/L",
      low: 3.9,
      high: 5.4,
      age_min: 2.0,
      age_max: 3.0,
      sex: "any",
      source: "WS/T 780-2021",
      loinc: "2823-3",
    },
    {
      analyte: "potassium",
      label: "血清钾",
      unit: "mmol/L",
      low: 4.2,
      high: 5.9,
      age_min: 0.077,
      age_max: 2.0,
      sex: "any",
      source: "WS/T 780-2021",
      loinc: "2823-3",
    },
    // ===== 血清钠 =====
    {
      analyte: "sodium",
      label: "血清钠",
      unit: "mmol/L",
      low: 137.0,
      high: 147.0,
      age_min: 18.0,
      age_max: 130.0,
      sex: "any",
      source: "WS/T 404.3-2012",
      loinc: "2951-2",
    },
    {
      analyte: "sodium",
      label: "血清钠",
      unit: "mmol/L",
      low: 135.0,
      high: 145.0,
      age_min: 1.0,
      age_max: 18.0,
      sex: "any",
      source: "WS/T 780-2021",
      loinc: "2951-2",
    },
    {
      analyte: "sodium",
      label: "血清钠",
      unit: "mmol/L",
      low: 134.0,
      high: 143.0,
      age_min: 0.5,
      age_max: 1.0,
      sex: "any",
      source: "WS/T 780-2021",
      loinc: "2951-2",
    },
    {
      analyte: "sodium",
      label: "血清钠",
      unit: "mmol/L",
      low: 135.0,
      high: 150.0,
      age_min: 0.077,
      age_max: 0.5,
      sex: "any",
      source: "WS/T 780-2021",
      loinc: "2951-2",
    },
    // ===== 血清氯 =====
    {
      analyte: "chloride",
      label: "血清氯",
      unit: "mmol/L",
      low: 99.0,
      high: 110.0,
      age_min: 18.0,
      age_max: 130.0,
      sex: "any",
      source: "WS/T 404.3-2012",
      loinc: "2075-0",
    },
    {
      analyte: "chloride",
      label: "血清氯",
      unit: "mmol/L",
      low: 98.0,
      high: 110.0,
      age_min: 0.5,
      age_max: 18.0,
      sex: "any",
      source: "WS/T 780-2021",
      loinc: "2075-0",
    },
    {
      analyte: "chloride",
      label: "血清氯",
      unit: "mmol/L",
      low: 100.0,
      high: 116.0,
      age_min: 0.077,
      age_max: 0.5,
      sex: "any",
      source: "WS/T 780-2021",
      loinc: "2075-0",
    },
    // ===== 血清尿素 WS/T 404.5-2015（成人 20~79 按性别 × 60 岁）+ 儿童 =====
    {
      analyte: "urea",
      label: "血清尿素",
      unit: "mmol/L",
      low: 3.1,
      high: 8.0,
      age_min: 20.0,
      age_max: 60.0,
      sex: "M",
      source: "WS/T 404.5-2015",
      loinc: "3094-0",
    },
    {
      analyte: "urea",
      label: "血清尿素",
      unit: "mmol/L",
      low: 3.6,
      high: 9.5,
      age_min: 60.0,
      age_max: 80.0,
      sex: "M",
      source: "WS/T 404.5-2015",
      loinc: "3094-0",
    },
    {
      analyte: "urea",
      label: "血清尿素",
      unit: "mmol/L",
      low: 2.6,
      high: 7.5,
      age_min: 20.0,
      age_max: 60.0,
      sex: "F",
      source: "WS/T 404.5-2015",
      loinc: "3094-0",
    },
    {
      analyte: "urea",
      label: "血清尿素",
      unit: "mmol/L",
      low: 3.1,
      high: 8.8,
      age_min: 60.0,
      age_max: 80.0,
      sex: "F",
      source: "WS/T 404.5-2015",
      loinc: "3094-0",
    },
    {
      analyte: "urea",
      label: "血清尿素",
      unit: "mmol/L",
      low: 2.7,
      high: 7.0,
      age_min: 2.0,
      age_max: 18.0,
      sex: "M",
      source: "WS/T 780-2021",
      loinc: "3094-0",
    },
    {
      analyte: "urea",
      label: "血清尿素",
      unit: "mmol/L",
      low: 2.5,
      high: 6.5,
      age_min: 2.0,
      age_max: 18.0,
      sex: "F",
      source: "WS/T 780-2021",
      loinc: "3094-0",
    },
    // ===== 血清肌酐 =====
    {
      analyte: "creatinine",
      label: "血清肌酐",
      unit: "μmol/L",
      low: 57.0,
      high: 97.0,
      age_min: 20.0,
      age_max: 60.0,
      sex: "M",
      source: "WS/T 404.5-2015",
      loinc: "2160-0",
    },
    {
      analyte: "creatinine",
      label: "血清肌酐",
      unit: "μmol/L",
      low: 57.0,
      high: 111.0,
      age_min: 60.0,
      age_max: 80.0,
      sex: "M",
      source: "WS/T 404.5-2015",
      loinc: "2160-0",
    },
    {
      analyte: "creatinine",
      label: "血清肌酐",
      unit: "μmol/L",
      low: 41.0,
      high: 73.0,
      age_min: 20.0,
      age_max: 60.0,
      sex: "F",
      source: "WS/T 404.5-2015",
      loinc: "2160-0",
    },
    {
      analyte: "creatinine",
      label: "血清肌酐",
      unit: "μmol/L",
      low: 41.0,
      high: 81.0,
      age_min: 60.0,
      age_max: 80.0,
      sex: "F",
      source: "WS/T 404.5-2015",
      loinc: "2160-0",
    },
    {
      analyte: "creatinine",
      label: "血清肌酐",
      unit: "μmol/L",
      low: 52.0,
      high: 101.0,
      age_min: 16.0,
      age_max: 18.0,
      sex: "M",
      source: "WS/T 780-2021",
      loinc: "2160-0",
    },
    {
      analyte: "creatinine",
      label: "血清肌酐",
      unit: "μmol/L",
      low: 39.0,
      high: 76.0,
      age_min: 16.0,
      age_max: 18.0,
      sex: "F",
      source: "WS/T 780-2021",
      loinc: "2160-0",
    },
    {
      analyte: "creatinine",
      label: "血清肌酐",
      unit: "μmol/L",
      low: 37.0,
      high: 93.0,
      age_min: 13.0,
      age_max: 16.0,
      sex: "M",
      source: "WS/T 780-2021",
      loinc: "2160-0",
    },
    {
      analyte: "creatinine",
      label: "血清肌酐",
      unit: "μmol/L",
      low: 33.0,
      high: 75.0,
      age_min: 13.0,
      age_max: 16.0,
      sex: "F",
      source: "WS/T 780-2021",
      loinc: "2160-0",
    },
    // ===== 血清总钙 WS/T 404.6-2015 / WS/T 780-2021 =====
    {
      analyte: "calcium",
      label: "血清总钙",
      unit: "mmol/L",
      low: 2.11,
      high: 2.52,
      age_min: 18.0,
      age_max: 130.0,
      sex: "any",
      source: "WS/T 404.6-2015",
      loinc: "17861-6",
    },
    {
      analyte: "calcium",
      label: "血清总钙",
      unit: "mmol/L",
      low: 2.1,
      high: 2.8,
      age_min: 0.077,
      age_max: 18.0,
      sex: "any",
      source: "WS/T 780-2021",
      loinc: "17861-6",
    },
    // ===== 无机磷 =====
    {
      analyte: "phosphate",
      label: "血清无机磷",
      unit: "mmol/L",
      low: 0.85,
      high: 1.51,
      age_min: 18.0,
      age_max: 130.0,
      sex: "any",
      source: "WS/T 404.6-2015",
      loinc: "2777-1",
    },
    // ===== 镁 =====
    {
      analyte: "magnesium",
      label: "血清镁",
      unit: "mmol/L",
      low: 0.75,
      high: 1.02,
      age_min: 18.0,
      age_max: 130.0,
      sex: "any",
      source: "WS/T 404.6-2015",
      loinc: "2601-3",
    },
    // ===== 肌酸激酶 WS/T 404.7-2015 =====
    {
      analyte: "ck",
      label: "肌酸激酶",
      unit: "U/L",
      low: 50.0,
      high: 310.0,
      age_min: 18.0,
      age_max: 130.0,
      sex: "M",
      source: "WS/T 404.7-2015",
      loinc: "2157-6",
    },
    {
      analyte: "ck",
      label: "肌酸激酶",
      unit: "U/L",
      low: 40.0,
      high: 200.0,
      age_min: 18.0,
      age_max: 130.0,
      sex: "F",
      source: "WS/T 404.7-2015",
      loinc: "2157-6",
    },
    // ===== 乳酸脱氢酶 WS/T 404.7-2015 =====
    {
      analyte: "ldh",
      label: "乳酸脱氢酶",
      unit: "U/L",
      low: 120.0,
      high: 250.0,
      age_min: 18.0,
      age_max: 130.0,
      sex: "any",
      source: "WS/T 404.7-2015",
      loinc: "14804-9",
    },
    // ===== CRP WS/T 404.9-2026（<=6.0 mg/L，本表用上限型区间表示：low 0，high 6.0）=====
    {
      analyte: "crp",
      label: "C反应蛋白",
      unit: "mg/L",
      low: 0.0,
      high: 6.0,
      age_min: 18.0,
      age_max: 80.0,
      sex: "any",
      source: "WS/T 404.9-2026",
      loinc: "1988-5",
    },
    // ===== 动脉血气（常用参考；pH 为无量纲）=====
    {
      analyte: "ph",
      label: "动脉血 pH",
      unit: "",
      low: 7.35,
      high: 7.45,
      age_min: 18.0,
      age_max: 130.0,
      sex: "any",
      source: "常用血气参考（各院略有差异）",
      loinc: "2744-1",
    },
    {
      analyte: "paco2",
      label: "PaCO2",
      unit: "mmHg",
      low: 35.0,
      high: 45.0,
      age_min: 18.0,
      age_max: 130.0,
      sex: "any",
      source: "常用血气参考（各院略有差异）",
      loinc: "2019-8",
    },
    {
      analyte: "pao2",
      label: "PaO2",
      unit: "mmHg",
      low: 80.0,
      high: 100.0,
      age_min: 18.0,
      age_max: 130.0,
      sex: "any",
      source: "常用血气参考（各院略有差异）",
      loinc: "2703-7",
    },
    {
      analyte: "hco3",
      label: "碳酸氢盐 HCO3-",
      unit: "mmol/L",
      low: 22.0,
      high: 27.0,
      age_min: 18.0,
      age_max: 130.0,
      sex: "any",
      source: "常用血气参考（各院略有差异）",
      loinc: "1963-8",
    },
    {
      analyte: "be",
      label: "碱剩余 BE",
      unit: "mmol/L",
      low: -3.0,
      high: 3.0,
      age_min: 18.0,
      age_max: 130.0,
      sex: "any",
      source: "常用血气参考（各院略有差异）",
      loinc: "1960-4",
    },
    // ===== 血糖 / 糖化（指南切点，非 WS/T 404）=====
    {
      analyte: "glucose",
      label: "空腹血糖",
      unit: "mmol/L",
      low: 3.9,
      high: 6.1,
      age_min: 18.0,
      age_max: 130.0,
      sex: "any",
      source: "《中国2型糖尿病防治指南》空腹血糖正常 3.9~6.1（非 WS/T 404 范围）",
      loinc: "2345-7",
    },
    {
      analyte: "hba1c",
      label: "糖化血红蛋白",
      unit: "%",
      low: 4.0,
      high: 6.0,
      age_min: 18.0,
      age_max: 130.0,
      sex: "any",
      source: "常用参考；ADA/中国指南诊断切点 ≥6.5%（非参考区间）",
      loinc: "4548-4",
    },
    // ===== 凝血（常用参考）=====
    {
      analyte: "inr",
      label: "INR",
      unit: "",
      low: 0.8,
      high: 1.2,
      age_min: 18.0,
      age_max: 130.0,
      sex: "any",
      source: "常用凝血参考（各院试剂略有差异）",
      loinc: "6301-6",
    },
    {
      analyte: "aptt",
      label: "APTT",
      unit: "s",
      low: 25.0,
      high: 38.0,
      age_min: 18.0,
      age_max: 130.0,
      sex: "any",
      source: "常用凝血参考（各院试剂略有差异）",
      loinc: "3173-2",
    },
    {
      analyte: "pt",
      label: "PT",
      unit: "s",
      low: 11.0,
      high: 14.0,
      age_min: 18.0,
      age_max: 130.0,
      sex: "any",
      source: "常用凝血参考（各院试剂略有差异）",
      loinc: "5902-2",
    },
    {
      analyte: "fibrinogen",
      label: "纤维蛋白原",
      unit: "g/L",
      low: 2.0,
      high: 4.0,
      age_min: 18.0,
      age_max: 130.0,
      sex: "any",
      source: "常用凝血参考（各院试剂略有差异）",
      loinc: "3255-7",
    },
    // ===== 血清铁 WS/T 404.6-2015（按性别）=====
    {
      analyte: "iron",
      label: "血清铁",
      unit: "μmol/L",
      low: 10.6,
      high: 36.7,
      age_min: 20.0,
      age_max: 80.0,
      sex: "M",
      source: "WS/T 404.6-2015",
      loinc: "2498-4",
    },
    {
      analyte: "iron",
      label: "血清铁",
      unit: "μmol/L",
      low: 7.8,
      high: 32.2,
      age_min: 20.0,
      age_max: 80.0,
      sex: "F",
      source: "WS/T 404.6-2015",
      loinc: "2498-4",
    },
    // ===== WS/T 404.9-2026 新增项目（前白蛋白 / 转铁蛋白 / β2-微球蛋白）=====
    {
      analyte: "prealbumin",
      label: "前白蛋白",
      unit: "mg/L",
      low: 200.0,
      high: 430.0,
      age_min: 18.0,
      age_max: 79.0,
      sex: "M",
      source: "WS/T 404.9-2026",
      loinc: "4843-1",
    },
    {
      analyte: "prealbumin",
      label: "前白蛋白",
      unit: "mg/L",
      low: 180.0,
      high: 350.0,
      age_min: 18.0,
      age_max: 79.0,
      sex: "F",
      source: "WS/T 404.9-2026",
      loinc: "4843-1",
    },
    {
      analyte: "transferrin",
      label: "转铁蛋白",
      unit: "g/L",
      low: 2.0,
      high: 3.6,
      age_min: 18.0,
      age_max: 79.0,
      sex: "any",
      source: "WS/T 404.9-2026",
      loinc: "3034-3",
    },
    {
      analyte: "beta2_microglobulin",
      label: "β2-微球蛋白",
      unit: "mg/L",
      low: 1.0,
      high: 2.3,
      age_min: 18.0,
      age_max: 60.0,
      sex: "any",
      source: "WS/T 404.9-2026",
      loinc: "1959-6",
    },
    {
      analyte: "beta2_microglobulin",
      label: "β2-微球蛋白",
      unit: "mg/L",
      low: 1.3,
      high: 3.0,
      age_min: 60.0,
      age_max: 79.0,
      sex: "any",
      source: "WS/T 404.9-2026",
      loinc: "1959-6",
    },
    // ===== 肝功能 WS/T 404.1-2012（成人，按性别；ALP 女还按 50 岁分界）=====
    {
      analyte: "alt",
      label: "丙氨酸氨基转移酶",
      unit: "U/L",
      low: 9.0,
      high: 50.0,
      age_min: 18.0,
      age_max: 130.0,
      sex: "M",
      source: "WS/T 404.1-2012",
      loinc: "1742-6",
    },
    {
      analyte: "alt",
      label: "丙氨酸氨基转移酶",
      unit: "U/L",
      low: 7.0,
      high: 40.0,
      age_min: 18.0,
      age_max: 130.0,
      sex: "F",
      source: "WS/T 404.1-2012",
      loinc: "1742-6",
    },
    {
      analyte: "ast",
      label: "天门冬氨酸氨基转移酶",
      unit: "U/L",
      low: 15.0,
      high: 40.0,
      age_min: 18.0,
      age_max: 130.0,
      sex: "M",
      source: "WS/T 404.1-2012",
      loinc: "1920-8",
    },
    {
      analyte: "ast",
      label: "天门冬氨酸氨基转移酶",
      unit: "U/L",
      low: 13.0,
      high: 35.0,
      age_min: 18.0,
      age_max: 130.0,
      sex: "F",
      source: "WS/T 404.1-2012",
      loinc: "1920-8",
    },
    {
      analyte: "alp",
      label: "碱性磷酸酶",
      unit: "U/L",
      low: 45.0,
      high: 125.0,
      age_min: 18.0,
      age_max: 130.0,
      sex: "M",
      source: "WS/T 404.1-2012",
      loinc: "6768-6",
    },
    {
      analyte: "alp",
      label: "碱性磷酸酶",
      unit: "U/L",
      low: 35.0,
      high: 100.0,
      age_min: 20.0,
      age_max: 50.0,
      sex: "F",
      source: "WS/T 404.1-2012",
      loinc: "6768-6",
    },
    {
      analyte: "alp",
      label: "碱性磷酸酶",
      unit: "U/L",
      low: 50.0,
      high: 135.0,
      age_min: 50.0,
      age_max: 80.0,
      sex: "F",
      source: "WS/T 404.1-2012",
      loinc: "6768-6",
    },
    {
      analyte: "ggt",
      label: "γ-谷氨酰基转移酶",
      unit: "U/L",
      low: 10.0,
      high: 60.0,
      age_min: 18.0,
      age_max: 130.0,
      sex: "M",
      source: "WS/T 404.1-2012",
      loinc: "2324-2",
    },
    {
      analyte: "ggt",
      label: "γ-谷氨酰基转移酶",
      unit: "U/L",
      low: 7.0,
      high: 45.0,
      age_min: 18.0,
      age_max: 130.0,
      sex: "F",
      source: "WS/T 404.1-2012",
      loinc: "2324-2",
    },
    // ===== 蛋白 WS/T 404.2-2012 =====
    {
      analyte: "total_protein",
      label: "血清总蛋白",
      unit: "g/L",
      low: 65.0,
      high: 85.0,
      age_min: 18.0,
      age_max: 130.0,
      sex: "any",
      source: "WS/T 404.2-2012",
      loinc: "2885-2",
    },
    {
      analyte: "albumin",
      label: "血清白蛋白",
      unit: "g/L",
      low: 40.0,
      high: 55.0,
      age_min: 18.0,
      age_max: 130.0,
      sex: "any",
      source: "WS/T 404.2-2012",
      loinc: "1751-7",
    },
    // ===== 胆红素 WS/T 404.4-2018（成人 20~79，按性别；女 21，男/女 23 为通用上限——本表取男女分列）=====
    {
      analyte: "total_bilirubin",
      label: "血清总胆红素",
      unit: "μmol/L",
      low: 0.0,
      high: 26.0,
      age_min: 20.0,
      age_max: 80.0,
      sex: "M",
      source: "WS/T 404.4-2018",
      loinc: "1975-2",
    },
    {
      analyte: "total_bilirubin",
      label: "血清总胆红素",
      unit: "μmol/L",
      low: 0.0,
      high: 21.0,
      age_min: 20.0,
      age_max: 80.0,
      sex: "F",
      source: "WS/T 404.4-2018",
      loinc: "1975-2",
    },
    // ===== 淀粉酶 WS/T 404.8-2015 =====
    {
      analyte: "amylase",
      label: "血清淀粉酶",
      unit: "U/L",
      low: 35.0,
      high: 135.0,
      age_min: 20.0,
      age_max: 80.0,
      sex: "any",
      source: "WS/T 404.8-2015",
      loinc: "2313-9",
    },
    // ===== 儿童部分（WS/T 780-2021 补充：ALT/AST/总蛋白/白蛋白 粗分档，仅取文献明确列出的年龄档）=====
    {
      analyte: "alt",
      label: "丙氨酸氨基转移酶",
      unit: "U/L",
      low: 7.0,
      high: 30.0,
      age_min: 2.0,
      age_max: 13.0,
      sex: "any",
      source: "WS/T 780-2021",
      loinc: "1742-6",
    },
    {
      analyte: "ast",
      label: "天门冬氨酸氨基转移酶",
      unit: "U/L",
      low: 14.0,
      high: 44.0,
      age_min: 2.0,
      age_max: 13.0,
      sex: "any",
      source: "WS/T 780-2021",
      loinc: "1920-8",
    },
    {
      analyte: "total_protein",
      label: "血清总蛋白",
      unit: "g/L",
      low: 65.0,
      high: 84.0,
      age_min: 6.0,
      age_max: 13.0,
      sex: "any",
      source: "WS/T 780-2021",
      loinc: "2885-2",
    },
    {
      analyte: "albumin",
      label: "血清白蛋白",
      unit: "g/L",
      low: 39.0,
      high: 54.0,
      age_min: 0.5,
      age_max: 13.0,
      sex: "any",
      source: "WS/T 780-2021",
      loinc: "1751-7",
    },
  ]
}

///|
/// 项目别名归一化（把中文名/常用缩写映射到 analyte 标识）。
pub fn analyte_key(raw : String) -> String {
  // 先全角→半角（`ＡＬＴ` → `alt`、`Ｃ反应蛋白` → `c反应蛋白`），再去空白
  let k = to_halfwidth(raw.trim().to_owned()).to_lower()
  let compact = k.replace(old=" ", new="").replace(old="　", new="")
  match compact {
    "血清钾" | "血钾" | "钾" | "k" | "k+" => "potassium"
    "血清钠" | "血钠" | "钠" | "na" | "na+" => "sodium"
    "血清氯" | "血氯" | "氯" | "cl" | "cl-" => "chloride"
    "血清尿素" | "尿素" | "尿素氮" | "bun" | "urea" => "urea"
    "血清肌酐" | "肌酐" | "crea" | "cr" | "scr" => "creatinine"
    "血清总钙" | "血钙" | "总钙" | "钙" | "ca" | "ca2+" => "calcium"
    "无机磷" | "血清无机磷" | "磷" | "ip" | "p" => "phosphate"
    "镁" | "血清镁" | "mg" => "magnesium"
    "肌酸激酶" | "ck" | "cpk" => "ck"
    "乳酸脱氢酶" | "ldh" => "ldh"
    "c反应蛋白" | "crp" => "crp"
    "丙氨酸氨基转移酶" | "谷丙转氨酶" | "alt" | "gpt" => "alt"
    "天门冬氨酸氨基转移酶"
    | "天冬氨酸氨基转移酶"
    | "谷草转氨酶"
    | "ast"
    | "got" => "ast"
    "碱性磷酸酶" | "alp" | "akp" => "alp"
    "γ-谷氨酰基转移酶"
    | "γ-谷氨酰转肽酶"
    | "谷氨酰转肽酶"
    | "ggt"
    | "γ-gt" => "ggt"
    "血清总蛋白" | "总蛋白" | "tp" => "total_protein"
    "血清白蛋白" | "白蛋白" | "alb" | "albumin" => "albumin"
    "血清总胆红素" | "总胆红素" | "tbil" | "bil" | "tbili" =>
      "total_bilirubin"
    "血清淀粉酶" | "淀粉酶" | "amy" | "amylase" => "amylase"
    "血清铁" | "铁" | "iron" | "fe" | "si" => "iron"
    "前白蛋白" | "prealbumin" | "pa" | "palb" => "prealbumin"
    "转铁蛋白" | "transferrin" | "trf" => "transferrin"
    "β2-微球蛋白"
    | "β2微球蛋白"
    | "b2微球蛋白"
    | "β2-mg"
    | "b2-mg"
    | "beta2_microglobulin" => "beta2_microglobulin"
    "ph" | "ph值" | "酸碱度" | "动脉血ph" => "ph"
    "paco2" | "pco2" | "二氧化碳分压" => "paco2"
    "pao2" | "po2" | "氧分压" => "pao2"
    "hco3" | "hco3-" | "碳酸氢根" | "碳酸氢盐" | "co2结合力" =>
      "hco3"
    "be" | "碱剩余" | "碱超" => "be"
    "空腹血糖" | "血糖" | "葡萄糖" | "glu" | "bg" | "glucose" =>
      "glucose"
    "糖化血红蛋白" | "hba1c" | "ghb" => "hba1c"
    "inr" | "国际标准化比值" => "inr"
    "aptt" | "活化部分凝血活酶时间" => "aptt"
    "pt" | "凝血酶原时间" => "pt"
    "纤维蛋白原" | "fib" | "fibrinogen" => "fibrinogen"
    _ => compact
  }
}

///|
/// 按「项目 + 年龄（岁）+ 性别」查询中国标准参考区间。
/// 返回 `None` 表示该人群没有覆盖（例如成人项目查了 <18 岁、或项目不在表中）。
pub fn lookup_interval(
  analyte : String,
  age : Double,
  sex : Sex,
) -> IntervalRow? {
  let key = analyte_key(analyte)
  let sx = match sex {
    Male => "M"
    Female => "F"
  }
  let rows = interval_table()
  // 先精确按性别匹配，再回退到 "any"
  let mut any_hit : IntervalRow? = None
  for r in rows {
    if r.analyte != key {
      continue
    }
    if !(age >= r.age_min && age < r.age_max) {
      continue
    }
    if r.sex == sx {
      return Some(r)
    } else if r.sex == "any" {
      any_hit = Some(r)
    }
  }
  any_hit
}

///|
/// 把查询到的区间转成 `RangeForm`（直接用于判定 / 展示）。
pub fn interval_to_range(row : IntervalRow) -> RangeForm {
  Between(row.low, row.high)
}

///|
/// 表中全部 analyte 标识（去重、按出现顺序）。
pub fn list_interval_analytes() -> Array[String] {
  let out : Array[String] = []
  for r in interval_table() {
    if !out.contains(r.analyte) {
      out.push(r.analyte)
    }
  }
  out
}

///|
/// WS/T 402-2012 参考区间验证结果。
#derive(Debug, Eq)
pub(all) struct IntervalValidation {
  n : Int32 // 参考个体数
  out_of_range : Int32 // 落在参考区间外的个数
  ratio : Double // 超出比例
  pass : Bool // 是否通过验证（可直接使用该参考区间）
  note : String // 判定依据
}

///|
/// 参考区间验证（WS/T 402-2012）：
/// - 选 20 名合格参考个体：超出参考区间 ≤2 个 → 通过；否则另选 20 名重验；
/// - 参考个体多于 20 名：超出 ≤10% → 通过；否则另选至少 20 名重验；
/// - 少于 20 名：不满足验证前提，标记为不通过并说明（需补足样本）。
/// 输入为样本值数组（已换算到标准单位）；区间为闭区间 [low, high]。
pub fn validate_interval(
  samples : Array[Double],
  low : Double,
  high : Double,
) -> IntervalValidation {
  let n = samples.length()
  let mut out = 0
  for v in samples {
    if v < low || v > high {
      out = out + 1
    }
  }
  let ratio = if n == 0 { 0.0 } else { out.to_double() / n.to_double() }
  if n < 20 {
    return {
      n,
      out_of_range: out,
      ratio,
      pass: false,
      note: "样本不足 20 名：WS/T 402 要求至少 20 名合格参考个体才能验证",
    }
  }
  if n == 20 {
    let ok = out <= 2
    return {
      n,
      out_of_range: out,
      ratio,
      pass: ok,
      note: if ok {
        "20 名参考个体中超出 ≤2 个 → 通过验证，可直接使用该参考区间"
      } else {
        "20 名参考个体中超出 " +
        out.to_string() +
        " 个（>2）→ 未通过，应另选 20 名重新验证或查找原因"
      },
    }
  }
  // n > 20
  let ok = ratio <= 0.10
  {
    n,
    out_of_range: out,
    ratio,
    pass: ok,
    note: if ok {
      "共 " +
      n.to_string() +
      " 名，超出 " +
      out.to_string() +
      " 个（" +
      format_number(ratio * 100.0) +
      "% ≤ 10%）→ 通过验证"
    } else {
      "共 " +
      n.to_string() +
      " 名，超出 " +
      out.to_string() +
      " 个（" +
      format_number(ratio * 100.0) +
      "% > 10%）→ 未通过，应另选至少 20 名重新验证"
    },
  }
}

///|
/// 按「项目 + 年龄 + 性别」查标准参考区间后，再对样本做 WS/T 402 验证。
/// 查不到区间（未收录/人群未覆盖）返回 `None`。
pub fn validate_interval_by_name(
  analyte : String,
  age : Double,
  sex : Sex,
  samples : Array[Double],
) -> IntervalValidation? {
  match lookup_interval(analyte, age, sex) {
    None => None
    Some(row) => Some(validate_interval(samples, row.low, row.high))
  }
}

///|
/// 参考区间的「标准状态」：帮助使用者判断这条区间是现行国标、新发布国标、还是指南/常用参考。
/// 依据 source 字符串推导（不改区间表结构、零改动 70 条构造）：
/// - `WS/T 404.9-2026` → "已发布（2026-11-01 实施）"（2026-05-25 发布的新版）
/// - 其他 `WS/T 404.x` / `WS/T 780` → "现行国标（WS/T）"
/// - 其余（指南/常用参考）→ "指南/常用参考（非国标）"
pub fn interval_status(source : String) -> String {
  if source.contains("404.9-2026") {
    "已发布（2026-11-01 实施）"
  } else if source.has_prefix("WS/T ") {
    "现行国标（WS/T）"
  } else {
    "指南/常用参考（非国标）"
  }
}

///|
/// 区间表统计：按状态分组的条数（给报告/README 用）。
pub fn interval_status_counts() -> Array[(String, Int32)] {
  let out : Array[(String, Int32)] = []
  for r in interval_table() {
    let st = interval_status(r.source)
    let mut found = false
    for i in 0..<out.length() {
      if out[i].0 == st {
        out[i] = (st, out[i].1 + 1)
        found = true
      }
    }
    if !found {
      out.push((st, 1))
    }
  }
  out
}

///|
/// LOINC 码查询：按项目别名返回 LOINC 码（"2823-3" 等；未收录 → "-"）。
/// 采用「全表第一条该分析物记录的 loinc」——同一分析物的多行（年龄/性别分层）共享同一 LOINC 码。
pub fn loinc_of(analyte : String) -> String {
  let key = analyte_key(analyte)
  for r in interval_table() {
    if r.analyte == key {
      return r.loinc
    }
  }
  "-"
}

///|
/// 反向：LOINC 码 → 分析物标识（"2823-3" → "potassium"）；查不到 → None。
pub fn analyte_of_loinc(code : String) -> String? {
  let c = code.trim().to_owned()
  for r in interval_table() {
    if r.loinc == c {
      return Some(r.analyte)
    }
  }
  None
}

///|
/// LOINC 映射清单：`analyte\tlabel\tloinc`，每个分析物一行（去重、按出现顺序）。
/// 用于 `labguard loinc` 或 README 的映射表。
pub fn list_loinc() -> Array[String] {
  let seen : Array[String] = []
  let out : Array[String] = []
  for r in interval_table() {
    if !seen.contains(r.analyte) {
      seen.push(r.analyte)
      out.push(r.analyte + "\t" + r.label + "\t" + r.loinc)
    }
  }
  out
}

///|
/// 区间集差异对照：给出「国标」与「本院自定义」两组区间下，同一组样本的判定差异。
/// 这是「本地化」最直接的证据：同一批数据，按国标 vs 本院区间，判为异常的比例不同。
/// 用途：评审/质控时回答「本院区间和国标差多少」；也用于验证 `--ref` 是否该用。
#derive(Debug, Eq)
pub(all) struct IntervalDiff {
  analyte : String
  n : Int32
  std_low : Double
  std_high : Double
  local_low : Double
  local_high : Double
  std_abnormal : Int32 // 按国标判异常（不在区间内）的条数
  local_abnormal : Int32 // 按本院区间判异常的条数
}

///|
/// 对照「国标区间」与「本院区间」在样本上的异常计数差。
/// samples 为已换算到标准单位的数值数组；local 为 (low, high)。国标未覆盖 → None。
pub fn diff_interval(
  analyte : String,
  age : Double,
  sex : Sex,
  samples : Array[Double],
  local_low : Double,
  local_high : Double,
) -> IntervalDiff? {
  match lookup_interval(analyte, age, sex) {
    None => None
    Some(row) => {
      let mut std_bad = 0
      let mut local_bad = 0
      for v in samples {
        if v < row.low || v > row.high {
          std_bad = std_bad + 1
        }
        if v < local_low || v > local_high {
          local_bad = local_bad + 1
        }
      }
      Some({
        analyte: row.label,
        n: samples.length(),
        std_low: row.low,
        std_high: row.high,
        local_low,
        local_high,
        std_abnormal: std_bad,
        local_abnormal: local_bad,
      })
    }
  }
}

///|
/// `diff_interval` 的文本输出。
pub fn interval_diff_to_text(d : IntervalDiff) -> String {
  "「" +
  d.analyte +
  "」n=" +
  d.n.to_string() +
  "：国标 " +
  format_number(d.std_low) +
  "-" +
  format_number(d.std_high) +
  "（异常 " +
  d.std_abnormal.to_string() +
  " 条） vs 本院 " +
  format_number(d.local_low) +
  "-" +
  format_number(d.local_high) +
  "（异常 " +
  d.local_abnormal.to_string() +
  " 条）"
}
