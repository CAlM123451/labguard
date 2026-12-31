// 在线 demo 的 MoonBit 入口：把「检验文本 → 判定 + 危急值 + CPS」导出给浏览器（JS）。
// 通过 #export_name 暴露到 JS 全局；HTML 页面直接调用 `labguard_demo(text)`。

///|
/// 供浏览器调用：输入四列文本，返回 JSON 字符串（items / criticals / verifies / proximities）。
#export_name("labguard_demo")
pub fn labguard_demo(text : String) -> String {
  let items = @labguard.parse_items(text)
  let report = @labguard.analyze(items)
  let sb = StringBuilder()
  sb.write_string("{")
  // items
  sb.write_string("\"items\":[")
  for i, j in report.items {
    if i > 0 {
      sb.write_string(",")
    }
    let level = match j.judgement {
      Some(x) =>
        match x.level {
          LowN => "low"
          NormalN => "normal"
          HighN => "high"
        }
      None => "unknown"
    }
    // 无法判定时给出原因（依据列不再空白）：是「值不是数字」还是「参考范围解析不了」
    let note = match j.judgement {
      Some(x) => x.note
      None =>
        match @labguard.parse_number(j.item.value) {
          None =>
            "「" +
            j.item.value +
            "」不是数字 → 无法判定（不猜）"
          Some(_) =>
            match @labguard.parse_range(j.item.range) {
              None =>
                "参考范围「" +
                j.item.range +
                "」无法解析 → 无法判定"
              Some(_) => "无法判定"
            }
        }
    }
    sb.write_string(
      "{\"name\":\"" +
      escape(j.item.name) +
      "\",\"value\":\"" +
      escape(j.item.value) +
      "\",\"unit\":\"" +
      escape(j.item.unit) +
      "\",\"level\":\"" +
      level +
      "\",\"arrow\":\"" +
      @labguard.item_arrow(j) +
      "\",\"note\":\"" +
      escape(note) +
      "\"}",
    )
  }
  sb.write_string("],")
  // criticals
  sb.write_string("\"criticals\":[")
  for i, c in report.criticals {
    if i > 0 {
      sb.write_string(",")
    }
    sb.write_string(
      "{\"name\":\"" +
      escape(c.item.name) +
      "\",\"label\":\"" +
      escape(c.label) +
      "\",\"value\":\"" +
      escape(c.item.value) +
      "\",\"unit\":\"" +
      escape(c.item.unit) +
      "\",\"reason\":\"" +
      escape(c.reason) +
      "\"}",
    )
  }
  sb.write_string("],")
  // verifies
  sb.write_string("\"verifies\":[")
  for i, v in report.verifies {
    if i > 0 {
      sb.write_string(",")
    }
    sb.write_string("\"" + escape(v) + "\"")
  }
  sb.write_string("],")
  // proximities
  sb.write_string("\"proximities\":[")
  for i, p in report.proximities {
    if i > 0 {
      sb.write_string(",")
    }
    sb.write_string("\"" + escape(p) + "\"")
  }
  sb.write_string("]}")
  sb.to_string()
}

///|
/// 简单 JSON 字符串转义（引号 / 反斜杠 / 控制字符）。
/// RFC 8259 要求 U+0000–U+001F 全部转义，否则 JSON.parse 会抛
/// "Bad control character in string literal"。这里统一转成 \u00XX。
fn escape(s : String) -> String {
  let sb = StringBuilder()
  for ch in s {
    match ch {
      '"' => sb.write_string("\\\"")
      '\\' => sb.write_string("\\\\")
      '\n' => sb.write_string("\\n")
      '\r' => sb.write_string("\\r")
      '\t' => sb.write_string("\\t")
      _ =>
        if ch.to_int() < 0x20 {
          sb.write_string("\\u00" + hex2(ch.to_int()))
        } else {
          sb.write_char(ch)
        }
    }
  }
  sb.to_string()
}

///|
/// 0–255 的两位小写十六进制（用于 \u00XX 转义）。
/// 注意 hi 与 lo 可能相同（如 0x11），所以必须各查一遍，不能合并成一个条件。
fn hex2(n : Int32) -> String {
  let digits = "0123456789abcdef"
  let hi = n / 16 % 16
  let lo = n % 16
  let sb = StringBuilder()
  for i, c in digits {
    if i == hi {
      sb.write_char(c)
    }
  }
  for i, c in digits {
    if i == lo {
      sb.write_char(c)
    }
  }
  sb.to_string()
}

///|
/// 供浏览器调用：直接给数值 + 阈值 + CVi/CVa → CPS 的 JSON（演示「离阈值几个波动步」）。
#export_name("labguard_proximity")
pub fn labguard_proximity(
  value : String,
  threshold : String,
  cvi : String,
  cva : String,
  k : String,
) -> String {
  match
    (
      @labguard.parse_number(value),
      @labguard.parse_number(threshold),
      @labguard.parse_number(cvi),
      @labguard.parse_number(cva),
      @labguard.parse_number(k),
    ) {
    (Some(v), Some(t), Some(ci), Some(ca), Some(kk)) =>
      match @labguard.proximity_assess(v, t, ca, ci, kk.to_int()) {
        Some(r) =>
          "{\"ok\":true,\"steps\":" +
          @labguard.format_number(r.steps) +
          ",\"grade\":\"" +
          r.grade +
          "\",\"p\":" +
          @labguard.format_number(r.p_cross * 100.0) +
          ",\"note\":\"" +
          escape(r.note) +
          "\"}"
        None => "{\"ok\":false,\"error\":\"输入超出范围\"}"
      }
    _ => "{\"ok\":false,\"error\":\"请输入数字\"}"
  }
}

///|
/// 供浏览器调用：复核（audit）—— 5 列输入「名称|值|单位|仪器判定」，返回对比 JSON。
#export_name("labguard_audit")
pub fn labguard_audit(text : String, age : String, sex : String) -> String {
  match (@labguard.parse_number(age), parse_demo_sex(sex)) {
    (Some(a), Some(s)) => {
      let r = @labguard.audit_items(text, a, s)
      let sb = StringBuilder()
      sb.write_string(
        "{\"total\":" +
        r.total.to_string() +
        ",\"consistent\":" +
        r.consistent.to_string() +
        ",\"inconsistent\":" +
        r.inconsistent.to_string() +
        ",\"uncovered\":" +
        r.uncovered.to_string() +
        ",\"rows\":[",
      )
      for i, row in r.rows {
        if i > 0 {
          sb.write_string(",")
        }
        sb.write_string(
          "{\"name\":\"" +
          escape(row.name) +
          "\",\"value\":\"" +
          escape(row.value) +
          "\",\"unit\":\"" +
          escape(row.unit) +
          "\",\"verdict\":\"" +
          escape(row.verdict) +
          "\",\"note\":\"" +
          escape(row.note) +
          "\"}",
        )
      }
      sb.write_string("]}")
      sb.to_string()
    }
    _ => "{\"error\":\"年龄或性别无效\"}"
  }
}

///|
fn parse_demo_sex(s : String) -> @labguard.Sex? {
  let t = s.trim().to_upper()
  if t == "M" || t == "MALE" || t == "男" {
    Some(@labguard.Male)
  } else if t == "F" || t == "FEMALE" || t == "女" {
    Some(@labguard.Female)
  } else {
    None
  }
}
