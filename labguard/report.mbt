// 报告输出：批量判定后的汇总、文本报告与 JSON 报告。

///|
/// 一次批量判定的汇总：条目、危急值命中、需核实提示、计数。
#derive(Debug, Eq)
pub(all) struct Report {
  items : Array[JudgedItem]
  criticals : Array[CriticalHit]
  verifies : Array[String]
  total : Int32
  low_count : Int32
  normal_count : Int32
  high_count : Int32
  unknown_count : Int32
  proximities : Array[String] // CPS 预警提示（离危急阈值近但尚未越线的项）
}

///|
/// 对一批检验条目做「判定 + 危急值评估」，汇总成报告。
pub fn analyze(items : Array[LabItem]) -> Report {
  let judged : Array[JudgedItem] = []
  let criticals : Array[CriticalHit] = []
  let verifies : Array[String] = []
  let proximities : Array[String] = []
  let mut low = 0
  let mut normal = 0
  let mut high = 0
  let mut unknown = 0
  for item in items {
    let judgement = judge_item(item)
    let assessment = assess_critical(item)
    match judgement {
      Some(j) =>
        match j.level {
          LowN => low = low + 1
          NormalN => normal = normal + 1
          HighN => high = high + 1
        }
      None => unknown = unknown + 1
    }
    match assessment.hit {
      Some(h) => criticals.push(h)
      None => {
        // CPS：未命中危急值、但「离阈值近」（A/B 级）→ 给预警提示
        match (rule_id_for(item), parse_number(item.value)) {
          (Some(rid), Some(v)) =>
            match check_proximity(rid, v, 1.0, 1) {
              Some(note) =>
                // 只收「近」的（A/B 级，RD<2 步）；C/D 级太远，不刷屏
                if is_near_proximity(rid, v) {
                  proximities.push(
                    item.name +
                    " " +
                    item.value +
                    " " +
                    item.unit +
                    "：" +
                    note,
                  )
                }
              None => ()
            }
          _ => ()
        }
        match assessment.verify {
          Some(v) => verifies.push(v)
          None => ()
        }
      }
    }
    judged.push({ item, judgement, critical: assessment, })
  }
  {
    items: judged,
    criticals,
    verifies,
    total: items.length(),
    low_count: low,
    normal_count: normal,
    high_count: high,
    unknown_count: unknown,
    proximities,
  }
}

///|
/// 单项的「箭头」标记：高 ↑、低 ↓、正常 ""（空串）、无法判定 "?"。
/// 与 `level_arrow` 不同：无法判定也给出可区分的 "?"，便于化验单/JSON 直接显示。
pub fn item_arrow(j : JudgedItem) -> String {
  match j.judgement {
    Some(x) =>
      match x.level {
        LowN => "↓"
        NormalN => ""
        HighN => "↑"
      }
    None => "?"
  }
}

///|
/// 判定等级转成 JSON 字符串。
fn level_json(level : Level?) -> @json.Json {
  match level {
    Some(LowN) => @json.Json::string("low")
    Some(NormalN) => @json.Json::string("normal")
    Some(HighN) => @json.Json::string("high")
    None => @json.Json::null()
  }
}

///|
/// 把报告序列化为 JSON 文本（`indent = 2`）。
pub fn report_to_json(report : Report) -> String {
  @json.Json::object(report_json_map(report)).stringify(indent=2)
}

///|
/// 报告 + 派生指标 → JSON 文本（`derived` 作为根对象的附加字段）。
/// 用 `@json` 序列化，`note` 里的引号/反斜杠会被正确转义。
pub fn report_to_json_with_derived(
  report : Report,
  derived : Array[DerivedNote],
) -> String {
  let root = report_json_map(report)
  root.set("derived", derived_to_json(derived))
  @json.Json::object(root).stringify(indent=2)
}

///|
fn report_json_map(report : Report) -> Map[String, @json.Json] {
  let rows : Array[@json.Json] = []
  for j in report.items {
    let row : Map[String, @json.Json] = {
      "name": @json.Json::string(j.item.name),
      "value": @json.Json::string(j.item.value),
      "unit": @json.Json::string(j.item.unit),
      "range": @json.Json::string(j.item.range),
      "level": level_json(j.judgement.map(fn(x) { x.level })),
      "arrow": @json.Json::string(item_arrow(j)),
    }
    rows.push(@json.Json::object(row))
  }
  let crits : Array[@json.Json] = []
  for c in report.criticals {
    let row : Map[String, @json.Json] = {
      "rule_id": @json.Json::string(c.rule_id),
      "label": @json.Json::string(c.label),
      "reason": @json.Json::string(c.reason),
      "name": @json.Json::string(c.item.name),
      "value": @json.Json::string(c.item.value),
      "unit": @json.Json::string(c.item.unit),
    }
    crits.push(@json.Json::object(row))
  }
  let verify_rows : Array[@json.Json] = report.verifies.map(@json.Json::string)
  let summary : Map[String, @json.Json] = {
    "total": @json.Json::number(report.total.to_double()),
    "low": @json.Json::number(report.low_count.to_double()),
    "normal": @json.Json::number(report.normal_count.to_double()),
    "high": @json.Json::number(report.high_count.to_double()),
    "unknown": @json.Json::number(report.unknown_count.to_double()),
    "critical": @json.Json::number(report.criticals.length().to_double()),
  }
  let prox_rows : Array[@json.Json] = report.proximities.map(@json.Json::string)
  let root : Map[String, @json.Json] = {
    "items": @json.Json::array(rows),
    "summary": @json.Json::object(summary),
    "criticals": @json.Json::array(crits),
    "verifies": @json.Json::array(verify_rows),
    "proximities": @json.Json::array(prox_rows),
  }
  root
}

///|
/// 把报告渲染成人类可读的文本（用于 CLI 终端输出）。
pub fn report_to_text(report : Report) -> String {
  let sb = StringBuilder()
  sb.write_string("共 " + report.total.to_string() + " 项：正常 ")
  sb.write_string(report.normal_count.to_string())
  sb.write_string("，偏高 " + report.high_count.to_string())
  sb.write_string("，偏低 " + report.low_count.to_string())
  sb.write_string("，无法判定 " + report.unknown_count.to_string())
  sb.write_string("\n")
  for j in report.items {
    sb.write_string("  " + j.item.name + " " + j.item.value + " " + j.item.unit)
    sb.write_string("  [" + j.item.range + "]  ")
    match j.judgement {
      Some(x) =>
        sb.write_string(
          level_text(x.level) + level_arrow(x.level) + "（" + x.note + "）",
        )
      None => sb.write_string("无法判定")
    }
    sb.write_string("\n")
  }
  if report.criticals.length() > 0 {
    sb.write_string(
      "\n危急值 " + report.criticals.length().to_string() + " 项：\n",
    )
    for c in report.criticals {
      sb.write_string(
        "  ! " +
        c.label +
        "：" +
        c.item.name +
        " " +
        c.item.value +
        " " +
        c.item.unit +
        " —— " +
        c.reason +
        "\n",
      )
    }
  } else {
    sb.write_string("\n危急值 0 项。\n")
  }
  if report.verifies.length() > 0 {
    sb.write_string(
      "\n需核实 " + report.verifies.length().to_string() + " 项：\n",
    )
    for v in report.verifies {
      sb.write_string("  ? " + v + "\n")
    }
  }
  if report.proximities.length() > 0 {
    sb.write_string(
      "\n危急值临近（CPS）" +
      report.proximities.length().to_string() +
      " 项：\n",
    )
    for p in report.proximities {
      sb.write_string("  ~ " + p + "\n")
    }
  }
  sb.to_string()
}

///|
/// 把报告渲染成 Markdown 表格（用于粘贴到病历讨论、周报或 Issue）。
/// 危急值与需核实分别作为独立小节附在表格之后。
pub fn report_to_markdown(report : Report) -> String {
  let sb = StringBuilder()
  sb.write_string("# 检验结果判定报告\n\n")
  sb.write_string("| 项目 | 结果 | 单位 | 参考范围 | 判定 |\n")
  sb.write_string("| --- | --- | --- | --- | --- |\n")
  for j in report.items {
    let verdict = match j.judgement {
      Some(x) => level_text(x.level) + level_arrow(x.level)
      None => "无法判定"
    }
    sb.write_string(
      "| " +
      j.item.name +
      " | " +
      j.item.value +
      " | " +
      j.item.unit +
      " | " +
      j.item.range +
      " | " +
      verdict +
      " |\n",
    )
  }
  sb.write_string(
    "\n共 " +
    report.total.to_string() +
    " 项：正常 " +
    report.normal_count.to_string() +
    "，偏高 " +
    report.high_count.to_string() +
    "，偏低 " +
    report.low_count.to_string() +
    "，无法判定 " +
    report.unknown_count.to_string() +
    "。\n",
  )
  if report.criticals.length() > 0 {
    sb.write_string(
      "\n## 危急值（" + report.criticals.length().to_string() + "）\n\n",
    )
    for c in report.criticals {
      sb.write_string(
        "- **" +
        c.label +
        "**：" +
        c.item.name +
        " " +
        c.item.value +
        " " +
        c.item.unit +
        " —— " +
        c.reason +
        "\n",
      )
    }
  }
  if report.verifies.length() > 0 {
    sb.write_string(
      "\n## 需核实（" + report.verifies.length().to_string() + "）\n\n",
    )
    for v in report.verifies {
      sb.write_string("- " + v + "\n")
    }
  }
  if report.proximities.length() > 0 {
    sb.write_string(
      "\n## 危急值临近（CPS，" +
      report.proximities.length().to_string() +
      "）\n\n",
    )
    for p in report.proximities {
      sb.write_string("- " + p + "\n")
    }
  }
  sb.to_string()
}

///|
/// 自动补全只允许空单位或与标准区间一致的量纲。
/// 其它单位（如 mg/dL）先保持空范围，由调用方明确换算；避免直接和 mmol/L 区间比较。
fn has_standard_unit(raw_unit : String, standard_unit : String) -> Bool {
  let u = unit_key(raw_unit)
  u.is_empty() || u == unit_key(standard_unit)
}

///|
/// 用「中国标准参考区间」（WS/T 404 / 780）按年龄 + 性别补全参考范围。
/// 只处理 `range` 为空的条目；已有 range 的条目保持原样（用户自填优先）。
/// 返回补全后的条目数组与「补全了多少条」。
pub fn fill_ranges_from_standard(
  items : Array[LabItem],
  age : Double,
  sex : Sex,
) -> Array[LabItem] {
  let out : Array[LabItem] = []
  for it in items {
    if it.range.trim().is_empty() {
      match lookup_interval(it.name, age, sex) {
        Some(r) =>
          if has_standard_unit(it.unit, r.unit) {
            out.push({
              name: it.name,
              value: it.value,
              unit: it.unit,
              range: format_number(r.low) + "-" + format_number(r.high),
            })
          } else {
            out.push(it)
          }
        None => out.push(it)
      }
    } else {
      out.push(it)
    }
  }
  out
}

///|
/// 「化验单」样式的文本：像检验报告单一样分列（项目 / 结果 / 单位 / 参考范围 / 标记），
/// 并在危急值前打 `!!`、≥提示线前打 `!`。用于终端/PPT/教学——一屏看完。
pub fn report_to_slip(report : Report) -> String {
  let sb = StringBuilder()
  sb.write_string("检验结果判定单\n")
  sb.write_string("--------------------------------------------\n")
  sb.write_string("项目\t结果\t单位\t参考范围\t标记\n")
  for j in report.items {
    let flag = match j.judgement {
      Some(x) =>
        match x.level {
          LowN => "↓"
          NormalN => "正常"
          HighN => "↑"
        }
      None => "?"
    }
    // 危急值标 !!
    let crit = report.criticals.any(fn(c) {
      c.item.name == j.item.name && c.item.value == j.item.value
    })
    let mark = if crit { flag + " !!" } else { flag }
    sb.write_string(
      j.item.name +
      "\t" +
      j.item.value +
      "\t" +
      j.item.unit +
      "\t" +
      j.item.range +
      "\t" +
      mark +
      "\n",
    )
  }
  sb.write_string("--------------------------------------------\n")
  sb.write_string(
    "共 " +
    report.total.to_string() +
    " 项｜正常 " +
    report.normal_count.to_string() +
    "｜偏高 " +
    report.high_count.to_string() +
    "｜偏低 " +
    report.low_count.to_string() +
    "｜无法判定 " +
    report.unknown_count.to_string() +
    "｜危急值 " +
    report.criticals.length().to_string() +
    "\n",
  )
  for c in report.criticals {
    sb.write_string(
      "  !! " +
      c.label +
      "：" +
      c.item.name +
      " " +
      c.item.value +
      " " +
      c.item.unit +
      " —— " +
      c.reason +
      "\n",
    )
  }
  sb.to_string()
}
