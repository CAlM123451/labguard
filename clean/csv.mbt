// 数据清洗：CSV 健壮解析（引号/换行/BOM）+ 缺失/异常检测 + 清洗报告。
//
// 与 labguard 的分工：labguard = 临床检验判定；clean = **通用数据清洗**（任何 CSV）。

///|
/// 解析后的 CSV 表：表头 + 行。
#derive(Debug, Eq)
pub struct CsvTable {
  header : Array[String]
  rows : Array[Array[String]]
}

///|
/// 解析 CSV 文本（RFC 4180：双引号转义 `""`、引号内可含逗号/换行、BOM 剥离）。
pub fn parse_csv(text : String) -> CsvTable {
  let body = if text.has_prefix("\u{FEFF}") {
    text[1:].to_owned()
  } else {
    text
  }
  let records : Array[Array[String]] = []
  let cur : Array[String] = []
  let field = StringBuilder()
  let mut in_quote = false
  // 用 for-in 遍历字符（Char），需要 lookahead 时用 chars 数组
  let chars : Array[Char] = body.to_array()
  let n = chars.length()
  let mut i = 0
  while i < n {
    let ch = chars[i]
    if in_quote {
      if ch == '"' {
        if i + 1 < n && chars[i + 1] == '"' {
          field.write_char('"')
          i = i + 2
          continue
        }
        in_quote = false
      } else {
        field.write_char(ch)
      }
    } else if ch == '"' {
      in_quote = true
    } else if ch == ',' {
      cur.push(field.to_string())
      field.reset()
    } else if ch == '\n' {
      cur.push(field.to_string())
      field.reset()
      records.push(cur.copy())
      cur.clear()
    } else if ch == '\r' {
      // 忽略 CR（CRLF 时由 \n 结束）
    } else {
      field.write_char(ch)
    }
    i = i + 1
  }
  // 最后一个字段/行（若无尾部换行）
  if field.to_string().length() > 0 || cur.length() > 0 {
    cur.push(field.to_string())
    records.push(cur.copy())
  }
  if records.length() == 0 {
    return { header: [], rows: [], }
  }
  let header = records[0]
  let rows : Array[Array[String]] = []
  for j in 1..<records.length() {
    rows.push(records[j])
  }
  { header, rows, }
}

///|
/// 单列统计：缺失数。
#derive(Debug, Eq)
pub struct ColumnStats {
  name : String
  n : Int32
  missing : Int32
  numeric : Int32 // 可转数字的个数
  mean : Double?
  sd : Double?
  min : Double?
  max : Double?
  outliers : Int32 // |z|>3 的个数（对可转数字的值）
}

///|
/// 缺省值判定：空串 / `?` / `NA` / `N/A` / `null` / `nan`。
pub fn is_missing(s : String) -> Bool {
  let t = s.trim().to_lower()
  t.is_empty() ||
  t == "?" ||
  t == "na" ||
  t == "n/a" ||
  t == "null" ||
  t == "nan" ||
  t == "none"
}

///|
/// 尝试把字符串转成数字（解析失败 → None）。
fn to_num(s : String) -> Double? {
  Some(
    // 调用方已用 is_missing() 过滤空串/NA；这里只需「能解析就 Some，否则 None」
    // （parse_double 对非法串会 raise → catch → None；对 "nan" 等 is_missing 已拦）
    @string.parse_double(s.trim()),
  ) catch {
    _ => None
  }
}

///|
/// 对一列做「缺失 + 数值统计 + 离群」分析。
pub fn column_stats(table : CsvTable, col : Int32) -> ColumnStats? {
  if col < 0 || col >= table.header.length() {
    return None
  }
  let name = table.header[col]
  let vals : Array[Double] = []
  let mut missing = 0
  for row in table.rows {
    let s = if col < row.length() { row[col] } else { "" }
    if is_missing(s) {
      missing = missing + 1
    } else {
      match to_num(s) {
        Some(v) => vals.push(v)
        None => ()
      }
    }
  }
  let n = table.rows.length()
  let numeric = vals.length()
  let mut mean : Double? = None
  let mut sd : Double? = None
  let mut mn : Double? = None
  let mut mx : Double? = None
  let mut outliers = 0
  if numeric > 0 {
    let mut s = 0.0
    let mut lo = vals[0]
    let mut hi = vals[0]
    for v in vals {
      s = s + v
      if v < lo {
        lo = v
      }
      if v > hi {
        hi = v
      }
    }
    let mu = s / numeric.to_double()
    let mut ss = 0.0
    for v in vals {
      let d = v - mu
      ss = ss + d * d
    }
    let sigma = if numeric >= 2 {
      @math.pow(ss / (numeric - 1).to_double(), 0.5)
    } else {
      0.0
    }
    mean = Some(mu)
    sd = Some(sigma)
    mn = Some(lo)
    mx = Some(hi)
    if sigma > 0.0 {
      for v in vals {
        let z = (v - mu) / sigma
        let az = if z < 0.0 { -z } else { z }
        if az > 3.0 {
          outliers = outliers + 1
        }
      }
    }
  }
  Some({ name, n, missing, numeric, mean, sd, min: mn, max: mx, outliers, })
}

///|
/// 清洗报告（一页）：每列统计 + 总缺失率。
pub fn clean_report(table : CsvTable) -> String {
  let sb = StringBuilder()
  let n = table.rows.length()
  let cols = table.header.length()
  sb.write_string(
    "数据清洗报告：行=" +
    n.to_string() +
    " 列=" +
    cols.to_string() +
    "\n",
  )
  for c in 0..<cols {
    // 0<=c<cols 时 column_stats 必为 Some（None 只在越界时出现）→ unwrap 安全
    let st = column_stats(table, c).unwrap()
    sb.write_string(
      "  " +
      st.name +
      "\t缺失=" +
      st.missing.to_string() +
      "\t数值=" +
      st.numeric.to_string() +
      "\t离群(|z|>3)=" +
      st.outliers.to_string(),
    )
    if st.mean is Some(m) && st.sd is Some(s) {
      sb.write_string("\t均值=" + fmt3(m) + "\tSD=" + fmt3(s))
    }
    sb.write_string("\n")
  }
  sb.to_string()
}

///|
/// 数字格式化（最多 3 位小数，去尾零）。
fn fmt3(x : Double) -> String {
  // 四舍五入到 3 位小数后直接 to_string（MoonBit 的 Double::to_string 不产生尾零）
  ((x * 1000.0).round() / 1000.0).to_string()
}
