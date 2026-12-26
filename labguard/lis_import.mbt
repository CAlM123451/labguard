// LIS / 仪器数据导入：把「测完」的测量数据（HL7 v2 ORU 消息 或 CSV 导出）转成 LabItem。
//
// 背景：labguard 不做测量；它要能接住仪器/LIS「测完」给的数据。主流两种：
//   1. HL7 v2 ORU^R01（检验结果消息）：OBX 段 `OBX|1|NM|2823-3^血清钾^LN||6.8|mmol/L|3.5-5.5|H|...`
//      字段：OBX|...|观察标识(编码^名称^体系)|...|值|单位|参考范围|异常标志...
//      → 用编码（LOINC）或名称映射到本项目，参考范围取 OBX-7。
//   2. CSV 导出（LIS 报表）：表头含 `code`（或 loinc）、`name`、`value`、`unit`、`range`
//      → 按表头列名取（大小写不敏感；没有表头时退回 4 列 名称|数值|单位|参考范围）。
//
// 设计：只做「解析 → Array[LabItem]」，不改变判定逻辑（判定/危急值/CPS 仍走原路径）。

///|
/// HL7 字段分隔符：`|`；组成部分分隔 `^`。
/// 把一行按顶层分隔符切（不处理转义，仅 2.3~2.5 的常见形态）。
fn split_hl7(line : String, sep : String) -> Array[String] {
  line.split(sep).map(fn(s) { s.trim().to_owned() }).collect()
}

///|
/// 解析 HL7 v2 ORU 消息文本 → LabItem 数组。
/// 只读 OBX 段；`OBX` 有 5 个以上字段时取「标识、值、单位、参考范围」。
/// 观察标识形如 `2823-3^血清钾^LN`：优先用第 2 个成分（名称）→ 若空用第 1 个（编码）。
/// 也接受纯编码（`2823-3`）——交给 `analyte_key` 的 LOINC 映射。
pub fn parse_hl7_oru(text : String) -> Array[LabItem] {
  let items : Array[LabItem] = []
  for raw in text.split("\n") {
    let line = raw.trim().to_owned()
    if !line.has_prefix("OBX") {
      continue
    }
    let f = split_hl7(line, "|")
    // OBX-1 序号、OBX-2 值类型（NM/ST…）、OBX-3 观察标识、OBX-4 子标识、OBX-5 值、OBX-6 单位、OBX-7 参考范围
    if f.length() < 8 {
      continue
    }
    let id_parts = split_hl7(f[3], "^")
    let code = id_parts[0] // split 至少返回 1 段
    let name = if id_parts.length() > 1 && !id_parts[1].is_empty() {
      id_parts[1]
    } else {
      code
    }
    let value = f[5]
    let unit = f[6]
    let range = f[7]
    // 跳过「无值」的 OBX（如取消项）
    if value.is_empty() || (value == "0" && range.is_empty()) {
      continue
    }
    items.push({ name, value, unit, range, })
  }
  items
}

///|
/// 解析 CSV（LIS 导出）：首行为表头，按列名找 `code`/`loinc`、`name`、`value`、`unit`、`range`；
/// 找不到表头（第一行没有 value 列）时退回 4 列 `名称,数值,单位,参考范围`。
pub fn parse_csv_export(text : String) -> Array[LabItem] {
  let lines = text.split("\n").map(fn(x) { x.trim().to_owned() }).collect()
  let items : Array[LabItem] = []
  let header = lines[0]
    .split(",")
    .map(fn(x) { x.trim().to_lower().to_owned() })
    .collect()
  let ci = fn(names : Array[String]) -> Int32? {
    for i, h in header {
      if names.contains(h) {
        return Some(i)
      }
    }
    None
  }
  let idx_val = ci(["value", "result", "结果", "值"])
  if idx_val is None {
    // 无表头：退回 4 列
    for line in lines {
      let c = line.split(",").map(fn(x) { x.trim().to_owned() }).collect()
      if c.length() >= 2 {
        let unit = if c.length() >= 3 { c[2] } else { "" }
        let range = if c.length() >= 4 { c[3] } else { "" }
        items.push({ name: c[0], value: c[1], unit, range, })
      }
    }
    return items
  }
  let iv = idx_val.unwrap()
  let iname = ci(["name", "analyte", "项目", "名称", "项目名称"])
  let icode = ci(["code", "loinc", "loinc_code", "编码"])
  let iunit = ci(["unit", "单位"])
  let irange = ci([
    "range", "ref_range", "reference", "参考范围", "参考区间",
  ])
  for i, line in lines {
    // 首行是表头（有 value 列就说明是表头；无 name/code 列也可能）
    if i == 0 {
      continue
    }
    let c = line.split(",").map(fn(x) { x.trim().to_owned() }).collect()
    if c.length() <= iv || c[iv].is_empty() {
      continue
    }
    let name = match (icode, iname) {
      (Some(k), Some(n)) =>
        if c.length() > n && !c[n].is_empty() {
          c[n]
        } else if c.length() > k {
          c[k]
        } else {
          ""
        }
      (Some(k), None) => if c.length() > k { c[k] } else { "" }
      (None, Some(n)) => if c.length() > n { c[n] } else { "" }
      _ => ""
    }
    let unit = match iunit {
      Some(k) => if c.length() > k { c[k] } else { "" }
      None => ""
    }
    let range = match irange {
      Some(k) => if c.length() > k { c[k] } else { "" }
      None => ""
    }
    items.push({ name, value: c[iv], unit, range, })
  }
  items
}

///|
/// LOINC 码 → 常用中文名（供「只给了编码」的 LIS 数据用；40 条规则 + 34 分析物覆盖的常用项）。
/// 未收录 → None。也接受纯「中文名」原样（返回 None，由 analyte_key 走别的路）。
pub fn loinc_to_name(code : String) -> String? {
  match code.trim() {
    "2823-3" => Some("血清钾")
    "2951-2" => Some("血清钠")
    "2075-0" => Some("血清氯")
    "2160-0" => Some("血清肌酐")
    "17861-6" => Some("血清总钙")
    "2777-1" => Some("血清无机磷")
    "2601-3" => Some("血清镁")
    "2345-7" => Some("血糖")
    "1742-6" => Some("谷丙转氨酶")
    "1920-8" => Some("谷草转氨酶")
    "6768-6" => Some("碱性磷酸酶")
    "2324-2" => Some("γ-谷氨酰基转移酶")
    "1751-7" => Some("血清白蛋白")
    "2885-2" => Some("血清总蛋白")
    "1975-2" => Some("血清总胆红素")
    "2313-9" => Some("血清淀粉酶")
    "1798-8" => Some("血清淀粉酶")
    "2498-4" => Some("血清铁")
    "14804-9" => Some("乳酸脱氢酶")
    "2157-6" => Some("肌酸激酶")
    "1988-5" => Some("C反应蛋白")
    "4548-4" => Some("糖化血红蛋白")
    "2744-1" => Some("动脉血pH")
    "2019-8" => Some("PaCO2")
    "2703-7" => Some("PaO2")
    "1963-8" => Some("HCO3")
    "19235-1" => Some("标准碱剩余")
    "6301-6" => Some("INR")
    "3173-2" => Some("APTT")
    "5902-2" => Some("凝血酶原时间")
    "3255-7" => Some("纤维蛋白原")
    // —— 8 个「规则表有、区间表没有」的常见项（2026-12-26 用 LOINC API 校验过）——
    "10839-9" => Some("肌钙蛋白I")
    "718-7" => Some("血红蛋白")
    "777-3" => Some("血小板")
    "6690-2" => Some("白细胞")
    "2524-7" => Some("乳酸")
    "16362-6" => Some("血氨")
    "48066-5" => Some("D-二聚体")
    "1994-3" => Some("离子钙")
    _ => None
  }
}

///|
/// 把「只有 LOINC 码」的 LabItem 的名称替换成中文名（便于规则/区间匹配）。
/// 已有中文名（非空且非纯编码）的不动；未收录的码保持原样。
pub fn normalize_loinc_names(items : Array[LabItem]) -> Array[LabItem] {
  let out : Array[LabItem] = []
  for it in items {
    match loinc_to_name(it.name) {
      Some(n) =>
        out.push({ name: n, value: it.value, unit: it.unit, range: it.range, })
      None => out.push(it)
    }
  }
  out
}

///|
/// 一键：HL7 ORU 文本或 CSV 文本（自动判断）→ LabItem（含 LOINC 码替换成中文名）。
/// 判断规则：含 `OBX|` → HL7；否则 CSV。返回 (items, 来源类型 "hl7"/"csv")。
pub fn import_lis_text(text : String) -> (Array[LabItem], String) {
  let body = if text.has_prefix("\u{FEFF}") {
    text[1:].to_owned()
  } else {
    text
  }
  let raw = if body.contains("OBX|") {
    parse_hl7_oru(body)
  } else {
    parse_csv_export(body)
  }
  (
    normalize_loinc_names(raw),
    if body.contains("OBX|") {
      "hl7"
    } else {
      "csv"
    },
  )
}
