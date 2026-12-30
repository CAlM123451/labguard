// 临床决策阈值（Clinical Decision Limit, CDL）—— 与「参考区间（RI）」不同层的判定。
//
// 文献：IFCC C-RIDL「Distinguishing reference intervals and clinical decision limits」
//       Ozarda et al, Crit Rev Clin Lab Sci 2018, PMID 30047297；
//       ADA Standards of Care 2024 (PMID 38078589)：空腹血糖 ≥7.0 mmol/L、HbA1c ≥6.5% → 糖尿病；
//       ADA：空腹血糖 5.6–6.9 → 空腹血糖受损（IFG）。
//
// RI 语义：「不在健康人群 95% 内」；CDL 语义：「达到疾病诊断/干预阈值」。
// 两者不能互替（见 docs/CDL_VS_RI.md：NHANES 血糖 RI 异常 19.5% vs CDL 9.65%）。

///|
/// 一条 CDL 规则：项目、阈值、方向、级别（诊断/受损）、出处。
#derive(Debug, Eq)
pub struct CdlRule {
  id : String
  label : String
  desc : String
  source : String
}

///|
/// CDL 判定结果。
#derive(Debug, Eq)
pub struct CdlHit {
  rule_id : String
  label : String
  message : String
  source : String
}

///|
/// 内置 CDL 规则（少量、带出处；用于演示「CDL 层」）。
fn cdl_rules() -> Array[CdlRule] {
  [
    {
      id: "cdl_glucose_dm",
      label: "空腹血糖·糖尿病",
      desc: "≥7.0 mmol/L",
      source: "ADA Standards of Care 2024 (PMID 38078589)",
    },
    {
      id: "cdl_glucose_ifg",
      label: "空腹血糖·空腹血糖受损(IFG)",
      desc: "5.6–6.9 mmol/L",
      source: "ADA Standards of Care 2024 (PMID 38078589)",
    },
    {
      id: "cdl_hba1c_dm",
      label: "HbA1c·糖尿病",
      desc: "≥6.5%",
      source: "ADA Standards of Care 2024 (PMID 38078589)",
    },
    {
      id: "cdl_urate_gout",
      label: "血尿酸·高尿酸血症(痛风)",
      desc: ">420 μmol/L",
      source: "中国高尿酸血症与痛风诊疗指南（2019）",
    },
    {
      id: "cdl_ldl_high",
      label: "LDL-C·升高(ASCVD 危险因素)",
      desc: "≥3.4 mmol/L（≥130 mg/dL）",
      source: "中国成人血脂异常防治指南（2016）",
    },
  ]
}

///|
/// 列出全部内置 CDL 规则。
pub fn list_cdl_rules() -> Array[String] {
  let out : Array[String] = []
  for r in cdl_rules() {
    out.push(r.id + "\t" + r.label + "\t" + r.desc + "\t" + r.source)
  }
  out
}

///|
/// 把项目名归一化（用于 CDL 匹配）。
fn cdl_key(name : String) -> String {
  let k = to_halfwidth(name.trim().to_owned()).to_lower()
  k.replace(old=" ", new="")
}

///|
/// 对一条检验结果做 CDL 判定（只覆盖内置的 5 条；未命中 → None）。
/// 注意：CDL 与「参考区间判定」是两套语义——这里只给「是否达到 CDL」。
pub fn assess_cdl(name : String, value : Double, unit : String) -> CdlHit? {
  let k = cdl_key(name)
  // 单位同样先全角→半角（`ｍｍｏｌ／Ｌ` → `mmol/l`）
  let u = to_halfwidth(unit.trim().to_owned()).to_lower()
  // 血糖（mmol/L）
  if k.contains("血糖") || k == "glu" || k == "glucose" || k == "fbg" {
    if u == "mmol/l" || u == "" {
      if value >= 7.0 {
        return Some({
          rule_id: "cdl_glucose_dm",
          label: "空腹血糖·糖尿病",
          message: "空腹血糖 " +
          format_number(value) +
          " ≥ 7.0 mmol/L（ADA 糖尿病诊断阈值）",
          source: "ADA Standards of Care 2024 (PMID 38078589)",
        })
      } else if value >= 5.6 {
        return Some({
          rule_id: "cdl_glucose_ifg",
          label: "空腹血糖·空腹血糖受损(IFG)",
          message: "空腹血糖 " +
          format_number(value) +
          " 在 5.6–6.9 mmol/L（IFG）",
          source: "ADA Standards of Care 2024 (PMID 38078589)",
        })
      }
    }
    return None
  }
  // HbA1c（%）
  if k.contains("a1c") || k.contains("糖化血红蛋白") {
    if u == "%" || u == "" {
      if value >= 6.5 {
        return Some({
          rule_id: "cdl_hba1c_dm",
          label: "HbA1c·糖尿病",
          message: "HbA1c " +
          format_number(value) +
          " ≥ 6.5%（ADA 糖尿病诊断阈值）",
          source: "ADA Standards of Care 2024 (PMID 38078589)",
        })
      }
    }
    return None
  }
  // 尿酸（μmol/L）
  if (k.contains("尿酸") && !k.contains("尿尿酸")) ||
    k == "ua" ||
    k == "uric" {
    // 注意「尿酸」以「尿」开头 → 不能用 contains("尿") 排除；这里用 !contains("尿尿酸")
    if !k.contains("尿尿酸") &&
      (u == "μmol/l" || u == "umol/l" || u == "") &&
      value > 420.0 {
      return Some({
        rule_id: "cdl_urate_gout",
        label: "血尿酸·高尿酸血症(痛风)",
        message: "血尿酸 " + format_number(value) + " > 420 μmol/L",
        source: "中国高尿酸血症与痛风诊疗指南（2019）",
      })
    }
    return None
  }
  // LDL-C
  if k.contains("ldl") || k.contains("低密度脂蛋白") {
    if (u == "mmol/l" || u == "") && value >= 3.4 {
      return Some({
        rule_id: "cdl_ldl_high",
        label: "LDL-C·升高",
        message: "LDL-C " + format_number(value) + " ≥ 3.4 mmol/L",
        source: "中国成人血脂异常防治指南（2016）",
      })
    }
  }
  None
}
