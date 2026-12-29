// 单位归一化与换算：把录入值换算到危急值规则使用的标准单位。

///|
/// 单位归一化：去空白、统一希腊字母 `μ/µ` → `u`、上标 `⁹/³/²` → `^9/^3/^2`、
/// `×` → `x`、全角 `/` → `/`，并转小写。
fn unit_key(raw : String) -> String {
  let t = raw.trim().to_owned()
  let sb = StringBuilder()
  for ch in t {
    let mapped = match ch {
      ' ' | '\t' | '\n' | '\r' | '　' => ""
      '×' => "x"
      'μ' | 'µ' => "u"
      '⁹' => "^9"
      '³' => "^3"
      '／' => "/"
      _ => ch.to_string().to_lower()
    }
    sb.write_string(mapped)
  }
  sb.to_string()
}

///|
/// 换算结果：换算后的数值 + 是否发生过换算 + 标准单位文本。
#derive(Debug, Eq)
pub(all) struct NormalizedUnit {
  value : Double
  converted : Bool
  unit : String
}

///|
/// 把 `(规则标识, 数值, 原始单位)` 换算到规则的标准单位。
/// 单位无法识别时返回 `None`（要求调用方提示核实，避免把单位错误当成危急值）。
pub fn convert_to_standard(
  rule_id : String,
  value : Double,
  raw_unit : String,
) -> NormalizedUnit? {
  let u = unit_key(raw_unit)
  match rule_id {
    "potassium" =>
      if u == "" || u == "mmol/l" || u == "meq/l" {
        Some({ value, converted: false, unit: "mmol/L", })
      } else if u == "mg/dl" {
        Some({ value: value / 3.91, converted: true, unit: "mmol/L", })
      } else {
        None
      }
    "sodium" =>
      if u == "" || u == "mmol/l" || u == "meq/l" {
        Some({ value, converted: false, unit: "mmol/L", })
      } else if u == "mg/dl" {
        Some({ value: value / 2.3, converted: true, unit: "mmol/L", })
      } else {
        None
      }
    "glucose" =>
      if u == "" || u == "mmol/l" {
        Some({ value, converted: false, unit: "mmol/L", })
      } else if u == "mg/dl" {
        Some({ value: value / 18.018, converted: true, unit: "mmol/L", })
      } else if u == "g/l" {
        Some({ value: value / 0.18016, converted: true, unit: "mmol/L", })
      } else {
        None
      }
    "troponin" =>
      if u == "" || u == "ng/ml" || u == "ug/l" {
        Some({ value, converted: false, unit: "ng/mL", })
      } else if u == "ng/l" || u == "pg/ml" {
        Some({ value: value / 1000.0, converted: true, unit: "ng/mL", })
      } else if u == "mg/l" {
        Some({ value: value * 1000.0, converted: true, unit: "ng/mL", })
      } else {
        None
      }
    "inr" =>
      if u == "" ||
        u == "inr" ||
        u == "比值" ||
        u == "ratio" ||
        u == "/" ||
        u == "pt-inr" ||
        u == "国际标准化比值" {
        Some({ value, converted: false, unit: "", })
      } else {
        None
      }
    "hemoglobin" =>
      if u == "" || u == "g/l" {
        Some({ value, converted: false, unit: "g/L", })
      } else if u == "g/dl" {
        Some({ value: value * 10.0, converted: true, unit: "g/L", })
      } else if u == "mg/dl" {
        Some({ value: value / 100.0, converted: true, unit: "g/L", })
      } else {
        None
      }
    "platelet" =>
      if u == "" ||
        u == "10^9/l" ||
        u == "x10^9/l" ||
        u == "10*9/l" ||
        u == "x10*9/l" ||
        u == "10e9/l" ||
        u == "x10e9/l" ||
        u == "10^3/ul" ||
        u == "x10^3/ul" {
        Some({ value, converted: false, unit: "*10^9/L", })
      } else if u == "/ul" || (u == "/l" && value > 1000000.0) {
        Some({ value: value / 1000.0, converted: true, unit: "*10^9/L", })
      } else {
        None
      }
    "creatinine" =>
      if u == "" || u == "umol/l" {
        Some({ value, converted: false, unit: "umol/L", })
      } else if u == "mg/dl" {
        Some({ value: value * 88.4, converted: true, unit: "umol/L", })
      } else if u == "mmol/l" {
        Some({ value: value * 1000.0, converted: true, unit: "umol/L", })
      } else {
        None
      }
    "ph" =>
      if u == "" || u == "ph" || u == "ph值" || u == "酸碱度" {
        Some({ value, converted: false, unit: "", })
      } else {
        None
      }
    "paco2" =>
      if u == "" || u == "mmhg" || u == "mm hg" {
        Some({ value, converted: false, unit: "mmHg", })
      } else if u == "kpa" {
        Some({ value: value * 7.50062, converted: true, unit: "mmHg", })
      } else {
        None
      }
    "pao2" =>
      if u == "" || u == "mmhg" || u == "mm hg" {
        Some({ value, converted: false, unit: "mmHg", })
      } else if u == "kpa" {
        Some({ value: value * 7.50062, converted: true, unit: "mmHg", })
      } else {
        None
      }
    "calcium" =>
      if u == "" || u == "mmol/l" {
        Some({ value, converted: false, unit: "mmol/L", })
      } else if u == "mg/dl" {
        Some({ value: value / 4.008, converted: true, unit: "mmol/L", })
      } else if u == "meq/l" {
        Some({ value: value / 2.0, converted: true, unit: "mmol/L", })
      } else {
        None
      }
    "lactate" =>
      if u == "" || u == "mmol/l" {
        Some({ value, converted: false, unit: "mmol/L", })
      } else if u == "mg/dl" {
        Some({ value: value / 9.0, converted: true, unit: "mmol/L", })
      } else {
        None
      }
    "ammonia" =>
      if u == "" || u == "umol/l" || u == "μmol/l" {
        Some({ value, converted: false, unit: "μmol/L", })
      } else if u == "ug/dl" || u == "μg/dl" {
        Some({ value: value * 0.587, converted: true, unit: "μmol/L", })
      } else {
        None
      }
    "bilirubin" =>
      if u == "" || u == "umol/l" || u == "μmol/l" {
        Some({ value, converted: false, unit: "μmol/L", })
      } else if u == "mg/dl" {
        Some({ value: value * 17.1, converted: true, unit: "μmol/L", })
      } else {
        None
      }
    "ck" =>
      if u == "" || u == "u/l" || u == "iu/l" {
        Some({ value, converted: false, unit: "U/L", })
      } else {
        None
      }
    "amylase" =>
      if u == "" || u == "u/l" || u == "iu/l" {
        Some({ value, converted: false, unit: "U/L", })
      } else {
        None
      }
    "d_dimer" =>
      if u == "" ||
        u == "mg/l" ||
        u == "mg/lfeu" ||
        u == "ug/ml" ||
        u == "μg/ml" {
        Some({ value, converted: false, unit: "mg/L FEU", })
      } else if u == "ug/l" || u == "μg/l" || u == "ng/ml" {
        // 1 mg/L = 1000 ng/mL；ng/mL → mg/L 需 ÷1000
        Some({ value: value / 1000.0, converted: true, unit: "mg/L FEU", })
      } else {
        None
      }
    "fibrinogen" =>
      if u == "" || u == "g/l" {
        Some({ value, converted: false, unit: "g/L", })
      } else if u == "mg/dl" {
        Some({ value: value / 100.0, converted: true, unit: "g/L", })
      } else {
        None
      }
    "wbc" =>
      if u == "" ||
        u == "10^9/l" ||
        u == "x10^9/l" ||
        u == "10*9/l" ||
        u == "x10*9/l" ||
        u == "10e9/l" ||
        u == "x10e9/l" ||
        u == "10^3/ul" ||
        u == "x10^3/ul" {
        Some({ value, converted: false, unit: "*10^9/L", })
      } else if u == "/ul" || (u == "/l" && value > 1000000.0) {
        Some({ value: value / 1000.0, converted: true, unit: "*10^9/L", })
      } else {
        None
      }
    "aptt" =>
      if u == "" || u == "s" || u == "秒" {
        Some({ value, converted: false, unit: "s", })
      } else {
        None
      }
    "ionized_calcium" =>
      if u == "" || u == "mmol/l" {
        Some({ value, converted: false, unit: "mmol/L", })
      } else if u == "meq/l" {
        Some({ value: value / 2.0, converted: true, unit: "mmol/L", })
      } else {
        None
      }
    "bicarbonate" =>
      if u == "" || u == "mmol/l" || u == "meq/l" {
        Some({ value, converted: false, unit: "mmol/L", })
      } else {
        None
      }
    "chloride" =>
      if u == "" || u == "mmol/l" || u == "meq/l" {
        Some({ value, converted: false, unit: "mmol/L", })
      } else if u == "mg/dl" {
        Some({ value: value / 3.545, converted: true, unit: "mmol/L", })
      } else {
        None
      }
    "magnesium" =>
      if u == "" || u == "mmol/l" {
        Some({ value, converted: false, unit: "mmol/L", })
      } else if u == "mg/dl" {
        Some({ value: value / 2.43, converted: true, unit: "mmol/L", })
      } else if u == "meq/l" {
        Some({ value: value / 2.0, converted: true, unit: "mmol/L", })
      } else {
        None
      }
    "alt" =>
      if u == "" || u == "u/l" || u == "iu/l" {
        Some({ value, converted: false, unit: "U/L", })
      } else {
        None
      }
    "ast" =>
      if u == "" || u == "u/l" || u == "iu/l" {
        Some({ value, converted: false, unit: "U/L", })
      } else {
        None
      }
    "procalcitonin" =>
      if u == "" || u == "ng/ml" || u == "ug/l" || u == "μg/l" {
        Some({ value, converted: false, unit: "ng/mL", })
      } else {
        None
      }
    "nt_probnp" =>
      if u == "" || u == "pg/ml" || u == "pg/mL" {
        Some({ value, converted: false, unit: "pg/mL", })
      } else if u == "ng/l" || u == "ng/L" {
        Some({ value, converted: true, unit: "pg/mL", })
      } else {
        None
      }
    "myoglobin" =>
      if u == "" || u == "ng/ml" {
        Some({ value, converted: false, unit: "ng/mL", })
      } else if u == "ng/l" {
        Some({ value: value / 1000.0, converted: true, unit: "ng/mL", })
      } else if u == "ug/l" || u == "μg/l" {
        // 1 μg/L = 1 ng/mL（1 μg = 1000 ng，1 L = 1000 mL）→ 数值不变，不是 ÷1000。
        // 旧版误按 ng/L 除以 1000 → 500 μg/L 被算成 0.5 ng/mL，把危急值（≥500）判成正常。
        Some({ value, converted: false, unit: "ng/mL", })
      } else {
        None
      }
    "ckmb" =>
      if u == "" || u == "u/l" || u == "iu/l" {
        Some({ value, converted: false, unit: "U/L", })
      } else {
        None
      }
    "hematocrit" =>
      if u == "" || u == "%" {
        Some({ value, converted: false, unit: "%", })
      } else {
        None
      }
    "rbc" =>
      if u == "" ||
        u == "10^12/l" ||
        u == "x10^12/l" ||
        u == "10*12/l" ||
        u == "10e12/l" ||
        u == "x10e12/l" {
        Some({ value, converted: false, unit: "10^12/L", })
      } else if u == "10^6/ul" || u == "x10^6/ul" || u == "/ul" {
        Some({ value: value / 1000000.0, converted: true, unit: "10^12/L", })
      } else if u == "million/ul" || u == "millions/cmm" || u == "million/mm3" {
        // 1 million/uL = 10^12/L（CKD 数据集用 millions/cmm）
        Some({ value, converted: false, unit: "10^12/L", })
      } else {
        None
      }
    "pt" =>
      if u == "" || u == "s" || u == "秒" {
        Some({ value, converted: false, unit: "s", })
      } else {
        None
      }
    "phosphorus" =>
      if u == "" || u == "mmol/l" {
        Some({ value, converted: false, unit: "mmol/L", })
      } else if u == "mg/dl" {
        Some({ value: value / 3.097, converted: true, unit: "mmol/L", })
      } else {
        None
      }
    "total_protein" =>
      if u == "" || u == "g/l" {
        Some({ value, converted: false, unit: "g/L", })
      } else if u == "g/dl" {
        Some({ value: value * 10.0, converted: true, unit: "g/L", })
      } else {
        None
      }
    "albumin" =>
      if u == "" || u == "g/l" {
        Some({ value, converted: false, unit: "g/L", })
      } else if u == "g/dl" {
        Some({ value: value * 10.0, converted: true, unit: "g/L", })
      } else {
        None
      }
    "urea" =>
      if u == "" || u == "mmol/l" {
        Some({ value, converted: false, unit: "mmol/L", })
      } else if u == "mg/dl" {
        Some({ value: value / 6.0, converted: true, unit: "mmol/L", })
      } else if u == "bunmg/dl" {
        Some({ value: value / 2.8, converted: true, unit: "mmol/L", })
      } else {
        None
      }
    "uric_acid" =>
      if u == "" || u == "umol/l" || u == "μmol/l" {
        Some({ value, converted: false, unit: "μmol/L", })
      } else if u == "mg/dl" {
        Some({ value: value * 59.48, converted: true, unit: "μmol/L", })
      } else {
        None
      }
    "cholinesterase" =>
      if u == "" || u == "u/l" || u == "iu/l" {
        Some({ value, converted: false, unit: "U/L", })
      } else if u == "ku/l" || u == "k u/l" {
        // kU/L → U/L ×1000（HCV 数据集等常用 kU/L：8.26 kU/L = 8260 U/L）
        Some({ value: value * 1000.0, converted: true, unit: "U/L", })
      } else {
        None
      }
    "triglyceride" =>
      if u == "" || u == "mmol/l" {
        Some({ value, converted: false, unit: "mmol/L", })
      } else if u == "mg/dl" {
        // 甘油三酯：mg/dL ÷ 88.57 = mmol/L（三油酸甘油酯 MW 885.7，1 mmol/L = 88.57 mg/dL）
        Some({ value: value / 88.57, converted: true, unit: "mmol/L", })
      } else {
        None
      }
    "anc" =>
      if u == "" ||
        u == "10^9/l" ||
        u == "x10^9/l" ||
        u == "10*9/l" ||
        u == "x10*9/l" ||
        u == "10e9/l" ||
        u == "x10e9/l" ||
        u == "10^3/ul" ||
        u == "x10^3/ul" {
        Some({ value, converted: false, unit: "*10^9/L", })
      } else if u == "/ul" || (u == "/l" && value > 1000000.0) {
        Some({ value: value / 1000.0, converted: true, unit: "*10^9/L", })
      } else {
        None
      }
    _ => None
  }
}
