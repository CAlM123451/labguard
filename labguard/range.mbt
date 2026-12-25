// 参考范围解析与数值文本解析。

///|
/// 去掉所有空白，并把全角/特殊符号归一化为半角：
/// `～ ~ — – −` → `-`，`≤` → `<=`，`≥` → `>=`，`＜` → `<`，`＞` → `>`，全角 `．` → `.`。
fn normalize_range_text(raw : String) -> String {
  let s = raw.trim().to_owned()
  let sb = StringBuilder()
  for ch in s {
    let mapped = match ch {
      '～' | '~' | '—' | '–' | '−' => "-"
      '≤' => "<="
      '≥' => ">="
      '＜' => "<"
      '＞' => ">"
      '＝' => "="
      '．' => "."
      _ => ch.to_string()
    }
    for m in mapped {
      if m != ' ' && m != '\t' && m != '\n' && m != '\r' && m != '　' {
        sb.write_char(m)
      }
    }
  }
  sb.to_string()
}

///|
/// 解析数值文本：允许首尾空白、正负号与千分位逗号（如 1,200）；空串、非数字、NaN、Infinity 返回 None。
pub fn parse_number(raw : String) -> Double? {
  let s = raw.trim().to_owned()
  if s.is_empty() {
    return None
  }
  // 去掉千分位逗号（`1,200` → `1200`），但保留「逗号即小数分隔符」以外的一切原样：
  // 仅当形如 `^\d{1,3}(,\d{3})+(\.\d+)?$` 时才去除，避免把 `1,5` 误当 15。
  let cleaned = strip_thousands(s)
  try {
    let v = @string.parse_double(cleaned)
    if v.is_finite() {
      Some(v)
    } else {
      None
    }
  } catch {
    _ => None
  }
}

///|
/// 千分位去逗号：只有严格符合 `1,234`、`12,345,678`、`1,234.5` 这种分组才处理；
/// 其它（如 `1,5`、`1,23`）原样返回，交给 parse_double 决定。
fn strip_thousands(s : String) -> String {
  if !s.contains(",") {
    return s
  }
  let body = if s.has_prefix("-") || s.has_prefix("+") {
    s[1:].to_owned()
  } else {
    s
  }
  let sign = if s.has_prefix("-") {
    "-"
  } else if s.has_prefix("+") {
    "+"
  } else {
    ""
  }
  let parts = body.split(".").map(fn(x) { x.to_owned() }).collect()
  let head = parts[0]
  let tail = if parts.length() >= 2 { "." + parts[1] } else { "" }
  let groups = head.split(",").map(fn(x) { x.to_owned() }).collect()
  if groups.length() < 2 {
    return s
  }
  let first = groups[0]
  if first.is_empty() || first.length() > 3 {
    return s
  }
  for i, g in groups {
    if i == 0 {
      continue
    }
    if g.length() != 3 {
      return s
    }
    for ch in g {
      if ch < '0' || ch > '9' {
        return s
      }
    }
  }
  for ch in first {
    if ch < '0' || ch > '9' {
      return s
    }
  }
  let sb = StringBuilder()
  sb.write_string(sign)
  for g in groups {
    sb.write_string(g)
  }
  sb.write_string(tail)
  sb.to_string()
}

///|
/// 把 `(比较符, 数值)` 组合成范围形态。
fn cmp_form(op : String, v : Double) -> RangeForm {
  match op {
    "<=" => AtMost(v, true)
    "<" => AtMost(v, false)
    ">=" => AtLeast(v, true)
    _ => AtLeast(v, false)
  }
}

///|
/// 解析参考范围文本，支持：
/// `3.5-5.5`、`3.5~5.5`、`3.5—5.5`、`3.5 – 5.5`、`<5.0`、`<=5.0`、`≤5.0`、
/// `>1.0`、`>=1.0`、`≥1.0`。区间要求 `low <= high`，否则返回 `None`。
pub fn parse_range(raw : String) -> RangeForm? {
  let t = normalize_range_text(raw)
  if t.is_empty() {
    return None
  }
  // 比较符写法（先匹配两字符操作符，避免 `<=5.0` 被拆成 `<` + `=5.0`）。
  let cmp_op : String? = if t.has_prefix("<=") {
    Some("<=")
  } else if t.has_prefix(">=") {
    Some(">=")
  } else if t.has_prefix("<") {
    Some("<")
  } else if t.has_prefix(">") {
    Some(">")
  } else {
    None
  }
  if cmp_op is Some(op) {
    let rest = t[op.length():].to_owned()
    return match parse_number(rest) {
      Some(v) => Some(cmp_form(op, v))
      None => None
    }
  }
  // 区间写法：按 `-` 分割，左右两侧必须都能解析为数字。
  let parts = t.split("-").collect()
  if parts.length() == 2 {
    return match
      (parse_number(parts[0].to_owned()), parse_number(parts[1].to_owned())) {
      (Some(low), Some(high)) =>
        if low <= high {
          Some(Between(low, high))
        } else {
          None
        }
      _ => None
    }
  }
  if parts.length() == 3 {
    // 形如 `-1.0-2.0`（下限为负）或 `-5--1`（上限也为负）。
    let low_text = parts[0].to_owned() + "-" + parts[1].to_owned()
    let high_text = if parts[2].is_empty() {
      // `-5--1` 拆分后可能是 ["", "5", "", "1"]，会在四段分支处理
      ""
    } else {
      parts[2].to_owned()
    }
    if !high_text.is_empty() {
      return match (parse_number(low_text), parse_number(high_text)) {
        (Some(low), Some(high)) =>
          if low <= high {
            Some(Between(low, high))
          } else {
            None
          }
        _ => None
      }
    }
  }
  if parts.length() == 4 && parts[0].is_empty() && parts[2].is_empty() {
    // 形如 `-5--1`：上下限都是负数。
    let low_text = "-" + parts[1].to_owned()
    let high_text = "-" + parts[3].to_owned()
    match (parse_number(low_text), parse_number(high_text)) {
      (Some(low), Some(high)) =>
        if low <= high {
          Some(Between(low, high))
        } else {
          None
        }
      _ => None
    }
  } else {
    None
  }
}

///|
/// 参考范围的规范文本表示（用于报告回显）。
pub fn range_to_text(r : RangeForm) -> String {
  match r {
    Between(low, high) => format_number(low) + "-" + format_number(high)
    AtMost(v, true) => "<=" + format_number(v)
    AtMost(v, false) => "<" + format_number(v)
    AtLeast(v, true) => ">=" + format_number(v)
    AtLeast(v, false) => ">" + format_number(v)
  }
}

///|
/// 数字格式化：最多保留两位小数，去掉无意义的尾零（`5.0` → `5`，`3.50` → `3.5`）。
pub fn format_number(x : Double) -> String {
  let rounded = (x * 100.0).round() / 100.0
  let s = rounded.to_string()
  if s.contains(".") {
    let mut out = s
    while out.has_suffix("0") {
      out = out[0:out.length() - 1].to_owned()
    }
    if out.has_suffix(".") {
      out = out[0:out.length() - 1].to_owned()
    }
    out
  } else {
    s
  }
}
