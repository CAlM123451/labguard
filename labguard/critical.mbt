// 危急值规则表与判定：名称匹配 → 单位换算 → 阈值判断 → 命中原因。

///|
/// 危急值规则：标识、中文名、阈值描述、以及该规则在标准单位下的判断函数。
priv struct CriticalRule {
  id : String
  label : String
  desc : String
  matches : (String) -> Bool
  check : (Double, LabItem) -> String?
}

///|
/// 检验项目名称归一化：去空白、转小写，便于匹配 `血钾` / `K+` / `k` 等写法。
fn name_key(raw : String) -> String {
  let t = raw.trim().to_owned()
  let sb = StringBuilder()
  for ch in t {
    if ch != ' ' && ch != '\t' && ch != '\n' && ch != '\r' && ch != '　' {
      sb.write_char(ch)
    }
  }
  sb.to_string().to_lower()
}

///|
/// 取参考范围的可解析上限（区间取 high，上限型取值；下限型没有上限）。
fn upper_limit_of_raw(range_raw : String) -> Double? {
  match parse_range(range_raw) {
    Some(Between(_, high)) => Some(high)
    Some(AtMost(v, _)) => Some(v)
    _ => None
  }
}

///|
/// 十二条常用危急值规则（阈值来自国内常用危急值报告制度，详见 README「规则与依据」）。
/// 前 8 条为基础项目；后 4 条为动脉血气（pH / PaCO2 / PaO2）与血钙（见 Issue #2）。
fn critical_rules() -> Array[CriticalRule] {
  [
    {
      id: "potassium",
      label: "血钾",
      desc: "<3.0 或 >6.0 mmol/L",
      matches: fn(key) {
        !key.contains("尿") &&
        (key.contains("血钾") || key == "钾" || key == "k" || key == "k+")
      },
      check: fn(val, _) {
        if val < 3.0 {
          Some("低于 3.0 mmol/L")
        } else if val > 6.0 {
          Some("高于 6.0 mmol/L")
        } else {
          None
        }
      },
    },
    {
      id: "sodium",
      label: "血钠",
      desc: "<120 或 >160 mmol/L",
      matches: fn(key) {
        !key.contains("尿") &&
        (key.contains("血钠") || key == "钠" || key == "na" || key == "na+")
      },
      check: fn(val, _) {
        if val < 120.0 {
          Some("低于 120 mmol/L")
        } else if val > 160.0 {
          Some("高于 160 mmol/L")
        } else {
          None
        }
      },
    },
    {
      id: "glucose",
      label: "血糖",
      desc: "<2.8 或 >22.2 mmol/L",
      matches: fn(key) {
        key.contains("血糖") ||
        key.contains("葡萄糖") ||
        key == "glu" ||
        key == "bg"
      },
      check: fn(val, _) {
        if val < 2.8 {
          Some("低于 2.8 mmol/L")
        } else if val > 22.2 {
          Some("高于 22.2 mmol/L")
        } else {
          None
        }
      },
    },
    {
      id: "troponin",
      label: "肌钙蛋白I",
      desc: "超参考上限 5 倍以上",
      matches: fn(key) {
        key.contains("肌钙蛋白i") ||
        key == "tni" ||
        key == "ctni" ||
        key == "hstni" ||
        key == "hsctni"
      },
      check: fn(val, item) {
        match upper_limit_of_raw(item.range) {
          Some(upper) =>
            if upper > 0.0 && val >= upper * 5.0 {
              Some("超参考上限 " + format_number(val / upper) + " 倍")
            } else {
              None
            }
          None => None
        }
      },
    },
    {
      id: "inr",
      label: "INR",
      desc: ">3.0",
      matches: fn(key) {
        key.contains("inr") || key.contains("国际标准化比值")
      },
      check: fn(val, _) { if val > 3.0 { Some("高于 3.0") } else { None } },
    },
    {
      id: "hemoglobin",
      label: "血红蛋白",
      desc: "<60 g/L",
      matches: fn(key) {
        if key.contains("糖化") {
          return false
        }
        key.contains("血红蛋白") || key == "hgb" || key == "hb"
      },
      check: fn(val, _) {
        if val < 60.0 {
          Some("低于 60 g/L")
        } else {
          None
        }
      },
    },
    {
      id: "platelet",
      label: "血小板",
      desc: "<30×10⁹/L",
      matches: fn(key) { key.contains("血小板") || key == "plt" },
      check: fn(val, _) {
        if val < 30.0 {
          Some("低于 30×10⁹/L")
        } else {
          None
        }
      },
    },
    {
      id: "creatinine",
      label: "肌酐",
      desc: ">707 μmol/L",
      matches: fn(key) {
        if key.contains("清除率") || key.contains("尿") {
          return false
        }
        key.contains("肌酐") || key == "crea" || key == "cr" || key == "scr"
      },
      check: fn(val, _) {
        if val > 707.0 {
          Some("高于 707 μmol/L")
        } else {
          None
        }
      },
    },
    {
      id: "ph",
      label: "动脉血气 pH",
      desc: "<7.20 或 >7.60",
      matches: fn(key) {
        if key.contains("尿") {
          return false
        }
        key == "ph" ||
        key == "ph值" ||
        key == "酸碱度" ||
        key.contains("血气ph")
      },
      check: fn(val, _) {
        if val < 7.20 {
          Some("低于 7.20（酸血症）")
        } else if val > 7.60 {
          Some("高于 7.60（碱血症）")
        } else {
          None
        }
      },
    },
    {
      id: "paco2",
      label: "PaCO2（二氧化碳分压）",
      desc: "<20 或 >70 mmHg",
      matches: fn(key) {
        if key.contains("尿") ||
          key.contains("呼末") ||
          key.contains("etco2") {
          return false
        }
        key == "paco2" || key == "pco2" || key.contains("二氧化碳分压")
      },
      check: fn(val, _) {
        if val < 20.0 {
          Some("低于 20 mmHg")
        } else if val > 70.0 {
          Some("高于 70 mmHg")
        } else {
          None
        }
      },
    },
    {
      id: "pao2",
      label: "PaO2（氧分压）",
      desc: "<40 mmHg",
      matches: fn(key) {
        if key.contains("尿") || key.contains("肺泡") {
          return false
        }
        key == "pao2" || key == "po2" || key.contains("氧分压")
      },
      check: fn(val, _) {
        if val < 40.0 {
          Some("低于 40 mmHg")
        } else {
          None
        }
      },
    },
    {
      id: "calcium",
      label: "血钙",
      desc: "<1.5 或 >3.5 mmol/L",
      matches: fn(key) {
        if key.contains("尿") ||
          key.contains("离子") ||
          key.contains("游离") {
          return false
        }
        key.contains("血钙") ||
        key == "钙" ||
        key == "ca" ||
        key == "ca2+" ||
        key.contains("总钙") ||
        key == "serum calcium"
      },
      check: fn(val, _) {
        if val < 1.5 {
          Some("低于 1.5 mmol/L")
        } else if val > 3.5 {
          Some("高于 3.5 mmol/L")
        } else {
          None
        }
      },
    },
  ]
}

///|
/// 评估一条检验结果的危急值风险。
/// 返回 `{ hit, verify }`：
/// - `hit = Some(...)` 命中危急值；
/// - `verify = Some(msg)` 名称命中规则但单位不匹配或缺参考上限，需要人工核实；
/// - 两者皆空表示未命中。
pub fn assess_critical(item : LabItem) -> CriticalAssessment {
  let key = name_key(item.name)
  if key.is_empty() {
    return { hit: None, verify: None, }
  }
  let val = match parse_number(item.value) {
    Some(v) => v
    None => return { hit: None, verify: None, }
  }
  let rules = critical_rules()
  for rule in rules {
    if !(rule.matches)(key) {
      continue
    }
    match convert_to_standard(rule.id, val, item.unit) {
      None =>
        return {
          hit: None,
          verify: Some(
            "单位「" +
            (if item.unit.trim().is_empty() { "未填" } else { item.unit }) +
            "」与" +
            rule.label +
            "不匹配，请核实后判定危急值",
          ),
        }
      Some(norm) => {
        // 肌钙蛋白依赖参考上限，缺失时无法判断「超上限 5 倍」。
        if rule.id == "troponin" {
          match upper_limit_of_raw(item.range) {
            Some(upper) =>
              if upper <= 0.0 {
                return {
                  hit: None,
                  verify: Some(
                    "肌钙蛋白I 缺少可解析的参考上限，请补充参考范围后核实危急值",
                  ),
                }
              }
            None =>
              return {
                hit: None,
                verify: Some(
                  "肌钙蛋白I 缺少可解析的参考上限，请补充参考范围后核实危急值",
                ),
              }
          }
        }
        match (rule.check)(norm.value, item) {
          None => return { hit: None, verify: None, }
          Some(reason) => {
            let full_reason = if norm.converted {
              "换算为 " +
              format_number(norm.value) +
              " " +
              norm.unit +
              "，" +
              reason
            } else {
              reason
            }
            return {
              hit: Some({
                rule_id: rule.id,
                label: rule.label,
                reason: full_reason,
                item,
              }),
              verify: None,
            }
          }
        }
      }
    }
  }
  { hit: None, verify: None, }
}

///|
/// 规则表的人类可读清单（用于 `labguard rules` 与 README），每行一条。
pub fn list_critical_rules() -> Array[String] {
  critical_rules().map(fn(rule) {
    rule.id + "\t" + rule.label + "\t" + rule.desc
  })
}
