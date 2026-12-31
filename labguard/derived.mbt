// 派生报告：从一批检验结果里**自动识别**能算的临床指标（eGFR / 校正钙 / AG / 渗透压），
// 并把它们作为「派生结果」附在报告后面。
//
// 设计取舍：派生计算只在**输入齐全且数值可解析**时才输出；缺项就跳过并给出「缺什么」，
// 不猜、不补默认值（与 judge_item / assess_critical 的「不猜」原则一致）。

///|
/// 派生结果：指标标识、显示名、数值文本、单位、说明/出处、缺失原因（如果有）。
#derive(Debug, Eq)
pub(all) struct DerivedNote {
  id : String
  label : String
  value : String
  unit : String
  note : String
  missing : String? // Some("缺 xxx") 表示输入不全而跳过
}

///|
/// 从条目里按名称找数值，并换算到公式要求的标准单位。
/// 数值无法解析或单位无法识别时返回 None，绝不把不同量纲直接代入公式。
fn find_value(
  items : Array[LabItem],
  names : Array[String],
  rule_id : String,
) -> Double? {
  for it in items {
    let k = name_key(it.name)
    for nm in names {
      if k == nm {
        match parse_number(it.value) {
          Some(v) => {
            // 胱抑素 C 的公式单位是 mg/L；没有独立危急值规则，仍要校验单位。
            if rule_id == "cystatin_c" {
              let u = unit_key(it.unit)
              return if u == "" || u == "mg/l" { Some(v) } else { None }
            }
            // 与危急值路径保持同一 BUN 口径：BUN/尿素氮 mg/dL ÷2.8。
            let unit_for_conv = if rule_id == "urea" &&
              (
                k == "bun" ||
                k.contains("尿素氮") ||
                k.contains("bloodureanitrogen")
              ) &&
              unit_key(it.unit) == "mg/dl" {
              "BUN mg/dL"
            } else {
              it.unit
            }
            return match convert_to_standard(rule_id, v, unit_for_conv) {
              Some(n) => Some(n.value)
              None => None
            }
          }
          None => return None
        }
      }
    }
  }
  None
}

///|
/// 从检验条目自动派生临床指标（eGFR / 校正钙 / AG / 渗透压）。
/// 需要额外参数（年龄、性别）才能算的指标，由调用方传入；不传则跳过并说明缺项。
pub fn derive_notes(
  items : Array[LabItem],
  age : Double?,
  sex : Sex?,
) -> Array[DerivedNote] {
  let out : Array[DerivedNote] = []
  // ① eGFR（CKD-EPI 2021）：肌酐 + 年龄 + 性别
  let crea = find_value(
    items,
    ["血肌酐", "肌酐", "crea", "cr", "scr", "creatinine"],
    "creatinine",
  )
  match (crea, age, sex) {
    (Some(c), Some(a), Some(s)) =>
      match ckd_epi_2021(c, a, s) {
        Some(r) =>
          out.push({
            id: "egfr",
            label: "eGFR（CKD-EPI 2021）",
            value: format_number(r.egfr),
            unit: "mL/min/1.73m²",
            note: r.stage + " · " + r.note,
            missing: None,
          })
        None =>
          out.push({
            id: "egfr",
            label: "eGFR（CKD-EPI 2021）",
            value: "—",
            unit: "mL/min/1.73m²",
            note: "输入超出适用范围（肌酐须 >0，年龄 18~120）",
            missing: Some("肌酐或年龄超出范围"),
          })
      }
    _ => {
      let mut miss = ""
      if crea is None {
        miss = "缺肌酐"
      }
      if age is None {
        miss = if miss.is_empty() { "缺年龄" } else { miss + "、年龄" }
      }
      if sex is None {
        miss = if miss.is_empty() { "缺性别" } else { miss + "、性别" }
      }
      out.push({
        id: "egfr",
        label: "eGFR（CKD-EPI 2021）",
        value: "—",
        unit: "mL/min/1.73m²",
        note: "未计算：" + miss,
        missing: Some(miss),
      })
    }
  }
  // ①b eGFR（CKD-EPI 2021 胱抑素 C / 肌酐-胱抑素 C 联合）：有胱抑素 C 时额外输出
  // 注：find_value 是「name_key 后精确相等」，name_key 已去空白 → 别名里不能带空格
  // （所以写 "cystatinc" 而不是 "cystatin c"）。
  let cys = find_value(
    items,
    ["胱抑素c", "胱抑素", "cysc", "cys", "cystatinc"],
    "cystatin_c",
  )
  match (cys, crea, age, sex) {
    (Some(cy), Some(c), Some(a), Some(s)) =>
      match ckd_epi_2021_cr_cys(c, cy, a, s) {
        Some(r) =>
          out.push({
            id: "egfr_crcys",
            label: "eGFR（CKD-EPI 2021 肌酐-胱抑素C）",
            value: format_number(r.egfr),
            unit: "mL/min/1.73m²",
            note: r.stage + " · " + r.note,
            missing: None,
          })
        None =>
          out.push({
            id: "egfr_crcys",
            label: "eGFR（CKD-EPI 2021 肌酐-胱抑素C）",
            value: "—",
            unit: "mL/min/1.73m²",
            note: "输入超出适用范围（肌酐/胱抑素C 须 >0，年龄 18~120）",
            missing: Some("肌酐或胱抑素C超出范围"),
          })
      }
    (Some(cy), _, Some(a), Some(s)) =>
      match ckd_epi_2021_cys(cy, a, s) {
        Some(r) =>
          out.push({
            id: "egfr_cys",
            label: "eGFR（CKD-EPI 2021 胱抑素C）",
            value: format_number(r.egfr),
            unit: "mL/min/1.73m²",
            note: r.stage + " · " + r.note,
            missing: None,
          })
        None =>
          out.push({
            id: "egfr_cys",
            label: "eGFR（CKD-EPI 2021 胱抑素C）",
            value: "—",
            unit: "mL/min/1.73m²",
            note: "输入超出适用范围（胱抑素C 须 >0，年龄 18~120）",
            missing: Some("胱抑素C或年龄超出范围"),
          })
      }
    _ => ()
  }
  // ② 校正钙（Payne）：总钙 + 白蛋白
  let ca = find_value(
    items,
    ["血钙", "总钙", "钙", "ca", "ca2+", "calcium"],
    "calcium",
  )
  let alb = find_value(items, ["白蛋白", "alb", "albumin"], "albumin")
  match (ca, alb) {
    (Some(c), Some(a)) =>
      match corrected_calcium(c, a) {
        Some(v) =>
          out.push({
            id: "corrected_calcium",
            label: "白蛋白校正钙（Payne）",
            value: format_number(v),
            unit: "mmol/L",
            note: "校正钙 = 总钙 + 0.02 × (40 − 白蛋白 g/L)",
            missing: None,
          })
        None =>
          out.push({
            id: "corrected_calcium",
            label: "白蛋白校正钙（Payne）",
            value: "—",
            unit: "mmol/L",
            note: "输入超出范围",
            missing: Some("总钙或白蛋白超出范围"),
          })
      }
    _ =>
      out.push({
        id: "corrected_calcium",
        label: "白蛋白校正钙（Payne）",
        value: "—",
        unit: "mmol/L",
        note: "未计算：" +
        (if ca is None { "缺总钙" } else { "缺白蛋白" }),
        missing: Some(if ca is None { "缺总钙" } else { "缺白蛋白" }),
      })
  }
  // ③ 阴离子间隙：Na + Cl + HCO3
  let na = find_value(items, ["血钠", "钠", "na", "na+", "sodium"], "sodium")
  let cl = find_value(
    items,
    ["血氯", "氯", "cl", "cl-", "chloride"],
    "chloride",
  )
  let hco3 = find_value(
    items,
    ["hco3", "hco3-", "碳酸氢根", "碳酸氢盐", "二氧化碳结合力"],
    "bicarbonate",
  )
  match (na, cl, hco3) {
    (Some(n), Some(c), Some(h)) =>
      match anion_gap(n, c, h) {
        Some(v) =>
          out.push({
            id: "anion_gap",
            label: "阴离子间隙（AG）",
            value: format_number(v),
            unit: "mmol/L",
            note: "AG = Na − (Cl + HCO3)，参考 8~14",
            missing: None,
          })
        None =>
          out.push({
            id: "anion_gap",
            label: "阴离子间隙（AG）",
            value: "—",
            unit: "mmol/L",
            note: "输入超出范围",
            missing: Some("Na / Cl / HCO3 超出范围"),
          })
      }
    _ => ()
  }
  // ④ 血浆渗透压：Na + 血糖 + 尿素
  let glu = find_value(
    items,
    ["血糖", "葡萄糖", "glu", "bg", "glucose"],
    "glucose",
  )
  let urea = find_value(items, ["尿素", "urea", "bun", "尿素氮"], "urea")
  match (na, glu, urea) {
    (Some(n), Some(g), Some(u)) =>
      match plasma_osmolarity(n, g, u) {
        Some(v) =>
          out.push({
            id: "osmolarity",
            label: "血浆计算渗透压",
            value: format_number(v),
            unit: "mOsm/kg",
            note: "2×Na + 血糖 + 尿素；参考 275~295",
            missing: None,
          })
        None =>
          out.push({
            id: "osmolarity",
            label: "血浆计算渗透压",
            value: "—",
            unit: "mOsm/kg",
            note: "输入超出范围",
            missing: Some("Na / 血糖 / 尿素超出范围"),
          })
      }
    _ => ()
  }
  // ⑤ 血气派生：pH + PaCO2 → 推算 HCO3⁻；pH + HCO3⁻ → SBE
  let ph = find_value(items, ["ph", "ph值", "酸碱度"], "ph")
  let paco2 = find_value(
    items,
    ["paco2", "pco2", "二氧化碳分压"],
    "paco2",
  )
  let hco3_in = find_value(
    items,
    ["hco3", "hco3-", "碳酸氢根", "碳酸氢盐"],
    "bicarbonate",
  )
  match (ph, paco2) {
    (Some(p), Some(c)) =>
      match hco3_from_ph_paco2(p, c) {
        Some(v) =>
          out.push({
            id: "hco3_calc",
            label: "HCO3⁻（由 pH+PaCO2 推算）",
            value: format_number(v),
            unit: "mmol/L",
            note: "Henderson-Hasselbalch；仅作交叉核对，不替代实测值",
            missing: None,
          })
        None =>
          out.push({
            id: "hco3_calc",
            label: "HCO3⁻（由 pH+PaCO2 推算）",
            value: "—",
            unit: "mmol/L",
            note: "输入超出范围（pH 6.5~8.0，PaCO2 0~200）",
            missing: Some("pH 或 PaCO2 超出范围"),
          })
      }
    _ => ()
  }
  // SBE：优先用实测 HCO3⁻；否则用推算值
  let hco3_use = match hco3_in {
    Some(v) => Some(v)
    None =>
      match (ph, paco2) {
        (Some(p), Some(c)) =>
          match hco3_from_ph_paco2(p, c) {
            Some(v) => Some(v)
            None => None
          }
        _ => None
      }
  }
  match (ph, hco3_use) {
    (Some(p), Some(h)) =>
      match standard_base_excess(p, h) {
        Some(v) =>
          out.push({
            id: "sbe",
            label: "标准碱剩余 SBE（估算）",
            value: format_number(v),
            unit: "mmol/L",
            note: if hco3_in is Some(_) {
              "0.9287 × (HCO3⁻ − 24.4 + 14.83 × (pH − 7.40))；用实测 HCO3⁻"
            } else {
              "0.9287 × (HCO3⁻ − 24.4 + 14.83 × (pH − 7.40))；用推算 HCO3⁻"
            },
            missing: None,
          })
        None =>
          out.push({
            id: "sbe",
            label: "标准碱剩余 SBE（估算）",
            value: "—",
            unit: "mmol/L",
            note: "输入超出范围",
            missing: Some("pH 或 HCO3⁻ 超出范围"),
          })
      }
    _ => ()
  }
  out
}

///|
/// 派生指标 → `@json.Json` 数组（供报告 JSON 使用，保证转义正确）。
pub fn derived_to_json(notes : Array[DerivedNote]) -> @json.Json {
  let arr : Array[@json.Json] = []
  for d in notes {
    let obj : Map[String, @json.Json] = {
      "id": @json.Json::string(d.id),
      "label": @json.Json::string(d.label),
      "value": @json.Json::string(d.value),
      "unit": @json.Json::string(d.unit),
      "note": @json.Json::string(d.note),
    }
    arr.push(@json.Json::object(obj))
  }
  @json.Json::array(arr)
}

///|
/// 派生指标的人类可读文本（每行一条）。
pub fn derived_to_text(notes : Array[DerivedNote]) -> String {
  let sb = StringBuilder()
  sb.write_string("派生指标：\n")
  for d in notes {
    sb.write_string(
      "  * " +
      d.label +
      " = " +
      d.value +
      " " +
      d.unit +
      "（" +
      d.note +
      "）\n",
    )
  }
  sb.to_string()
}

///|
/// 派生指标的 Markdown 表格（附在 Markdown 报告末尾）。
pub fn derived_to_markdown(notes : Array[DerivedNote]) -> String {
  let sb = StringBuilder()
  sb.write_string(
    "## 派生指标\n\n| 指标 | 数值 | 单位 | 说明 |\n| --- | --- | --- | --- |\n",
  )
  for d in notes {
    sb.write_string(
      "| " +
      d.label +
      " | " +
      d.value +
      " | " +
      d.unit +
      " | " +
      d.note +
      " |\n",
    )
  }
  sb.to_string()
}
