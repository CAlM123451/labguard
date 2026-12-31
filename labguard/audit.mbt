// 复核模式（audit）：把「仪器/本院报告的判定（↑↓/正常）」与「国标参考区间的判定」对照，
// 找出两者不一致的条目 —— 这是 LIS/仪器不会做的事，也是本库「规则层」的核心场景。
//
// 输入：每行 `名称 | 数值 | 单位 | 仪器判定`，仪器判定取：高/↑/H 或 低/↓/L 或 正常/N 或 留空。
// 区间来源：WS/T 404 / 780 中国参考区间表（按年龄 × 性别）；未覆盖的项目 → "未覆盖"。
// 输出：一致 / 不一致（仪器判 X、国标判 Y）/ 未覆盖 三类统计与逐条明细。

///|
/// 仪器判定（把 ↑↓/高/低 归一成三态）。
#derive(Debug, Eq)
pub(all) enum InstrumentFlag {
  IHigh
  ILow
  INormal
  IUnknown
}

///|
/// 一条复核结果：条目 + 仪器判定 + 国标判定 + 是否一致。
#derive(Debug, Eq)
pub(all) struct AuditRow {
  name : String
  value : String
  unit : String
  instrument : InstrumentFlag
  ours : Level? // 国标区间下的判定（None = 未覆盖）
  verdict : String // "一致" / "不一致" / "未覆盖"
  note : String
}

///|
/// 复核汇总。
#derive(Debug, Eq)
pub(all) struct AuditReport {
  rows : Array[AuditRow]
  total : Int32
  consistent : Int32
  inconsistent : Int32
  uncovered : Int32
}

///|
/// 把仪器判定的文本归一化：↑/高/H → IHigh；↓/低/L → ILow；正常/N/空 → INormal？空 → IUnknown。
pub fn instrument_flag(raw : String) -> InstrumentFlag {
  let t = raw.trim().to_owned()
  if t.is_empty() || t == "-" || t == "—" {
    IUnknown
  } else if t.contains("↑") || t.contains("高") || t == "H" || t == "h" {
    IHigh
  } else if t.contains("↓") || t.contains("低") || t == "L" || t == "l" {
    ILow
  } else if t.contains("正常") || t == "N" || t == "n" {
    INormal
  } else {
    IUnknown
  }
}

///|
/// 解析「复核输入」：每行 `名称 | 数值 | 单位 | 仪器判定`（| 或 Tab 分隔；# 注释与空行忽略）。
pub fn parse_audit_items(
  text : String,
) -> Array[(String, String, String, InstrumentFlag)] {
  let out : Array[(String, String, String, InstrumentFlag)] = []
  let body = if text.has_prefix("\u{FEFF}") {
    text[1:].to_owned()
  } else {
    text
  }
  for raw_line in body.split("\n") {
    let line = raw_line.trim().to_owned()
    if line.is_empty() || line.has_prefix("#") {
      continue
    }
    let delim = if line.contains("|") { "|" } else { "\t" }
    let f = line.split(delim).map(fn(s) { s.trim().to_owned() }).collect()
    if f.length() < 4 {
      continue
    }
    out.push((f[0], f[1], f[2], instrument_flag(f[3])))
  }
  out
}

///|
/// 将结果值换算到指定国标区间的单位；原始条目仍由调用方保留用于展示。
/// 空单位按标准单位处理；无法识别或换算后仍非同量纲时返回 None。
pub fn normalize_interval_value(
  name : String,
  row : IntervalRow,
  value : Double,
  raw_unit : String,
) -> NormalizedUnit? {
  let raw = unit_key(raw_unit)
  let standard = unit_key(row.unit)
  if raw.is_empty() || raw == standard {
    return Some({ value, converted: false, unit: row.unit, })
  }
  let key = name_key(name)
  // 国标 analyte 与危急值规则在三个项目上的历史 ID 不同，显式映射到单位规则。
  let rule_id = match row.analyte {
    "total_bilirubin" => "bilirubin"
    "phosphate" => "phosphorus"
    "hco3" => "bicarbonate"
    other => other
  }
  let unit_for_conv = if rule_id == "urea" &&
    (
      key == "bun" ||
      key.contains("尿素氮") ||
      key.contains("bloodureanitrogen")
    ) &&
    raw == "mg/dl" {
    "BUN mg/dL"
  } else {
    raw_unit
  }
  match convert_to_standard(rule_id, value, unit_for_conv) {
    Some(n) => if unit_key(n.unit) == standard { Some(n) } else { None }
    None => None
  }
}

///|
/// 复核：把每条「仪器判定」与「国标区间判定」对照。
/// 区间来自 lookup_interval（WS/T 404/780，按年龄 × 性别）；国标未覆盖的项目 → 未覆盖。
pub fn audit_items(text : String, age : Double, sex : Sex) -> AuditReport {
  let rows : Array[AuditRow] = []
  let mut consistent = 0
  let mut inconsistent = 0
  let mut uncovered = 0
  for it in parse_audit_items(text) {
    let (name, value, unit, ins) = it
    let evaluated = match
      (parse_number(value), lookup_interval(name, age, sex)) {
      (Some(v), Some(row)) =>
        match normalize_interval_value(name, row, v, unit) {
          Some(norm) =>
            Some((judge_value(norm.value, interval_to_range(row)), row, norm))
          None => None
        }
      _ => None
    }
    match evaluated {
      Some((ours, row, norm)) => {
        let verdict = match ins {
          IHigh =>
            match ours {
              HighN => "一致"
              NormalN => "不一致"
              LowN => "不一致"
            }
          ILow =>
            match ours {
              LowN => "一致"
              NormalN => "不一致"
              HighN => "不一致"
            }
          INormal =>
            match ours {
              NormalN => "一致"
              _ => "不一致"
            }
          IUnknown => "未判"
        }
        if verdict == "一致" {
          consistent = consistent + 1
        } else if verdict == "不一致" {
          inconsistent = inconsistent + 1
        }
        let conversion = if norm.converted {
          "；结果换算为 " + format_number(norm.value) + " " + norm.unit
        } else {
          ""
        }
        let note = "仪器 " +
          flag_text(ins) +
          " vs 国标 " +
          level_text(ours) +
          conversion +
          "（" +
          format_number(row.low) +
          "-" +
          format_number(row.high) +
          " " +
          row.unit +
          "，" +
          row.source +
          "）"
        rows.push({
          name,
          value,
          unit,
          instrument: ins,
          ours: Some(ours),
          verdict,
          note,
        })
      }
      None => {
        uncovered = uncovered + 1
        rows.push({
          name,
          value,
          unit,
          instrument: ins,
          ours: None,
          verdict: "未覆盖",
          note: "项目/人群未收录、数值无法解析或单位无法换算",
        })
      }
    }
  }
  { rows, total: rows.length(), consistent, inconsistent, uncovered, }
}

///|
fn flag_text(f : InstrumentFlag) -> String {
  match f {
    IHigh => "↑"
    ILow => "↓"
    INormal => "正常"
    IUnknown => "未判"
  }
}

///|
/// 复核报告的文本输出。
pub fn audit_to_text(r : AuditReport) -> String {
  let sb = StringBuilder()
  sb.write_string(
    "复核 " +
    r.total.to_string() +
    " 条：一致 " +
    r.consistent.to_string() +
    "，不一致 " +
    r.inconsistent.to_string() +
    "，未覆盖 " +
    r.uncovered.to_string() +
    "\n",
  )
  for row in r.rows {
    if row.verdict == "不一致" {
      sb.write_string(
        "  ! " +
        row.name +
        " " +
        row.value +
        " " +
        row.unit +
        "：" +
        row.note +
        "\n",
      )
    }
  }
  sb.to_string()
}
