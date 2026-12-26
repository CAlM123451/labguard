// 数据校验（schema / 约束）—— 「数据校验 + 清洗」的「校验」半边。
//
// 与 clean/csv.mbt（解析 + 清洗报告）互补：
//   csv.mbt  = 解析、缺失统计、离群检测（描述性）
//   validate = 规则校验：必填 / 范围 / 枚举 / 唯一 / 非负 → 列出违反项

///|
/// 一条校验规则（列名 + 约束）。
#derive(Debug, Eq)
pub(all) enum Rule {
  Required(String) // 该列不允许缺失
  Range(String, Double, Double) // 数值 ∈ [lo, hi]
  OneOf(String, Array[String]) // 取值 ∈ 给定集合
  Unique(String) // 该列非缺失值必须唯一
  NonNegative(String) // 数值 >= 0
}

///|
/// 一条违反记录。
#derive(Debug, Eq)
pub struct Violation {
  row : Int32 // 1-based 数据行号（0 = 列级问题，如缺列）
  column : String
  rule : String // required / range / one_of / unique / non_negative / missing_column
  message : String
}

///|
/// 按列名找列下标；找不到 → None。
fn col_index(table : CsvTable, name : String) -> Int32? {
  for i, h in table.header {
    if h == name {
      return Some(i)
    }
  }
  None
}

///|
/// 取某行某列的值（行长度不足 → 空串）。
fn cell(table : CsvTable, row : Int32, col : Int32) -> String {
  let r = table.rows[row]
  if col < r.length() {
    r[col]
  } else {
    ""
  }
}

///|
/// 尝试转数字（复用 @string.parse_double；失败 → None）。
fn cell_num(s : String) -> Double? {
  // 调用方已用 !is_missing(s) 过滤（含空串）→ 这里只需「能解析就 Some，否则 None」
  Some(@string.parse_double(s.trim())) catch {
    _ => None
  }
}

///|
/// 对表执行一组校验规则，返回所有违反项（空数组 = 全部通过）。
pub fn validate(table : CsvTable, rules : Array[Rule]) -> Array[Violation] {
  let out : Array[Violation] = []
  let n = table.rows.length()
  for rule in rules {
    match rule {
      Required(name) =>
        match col_index(table, name) {
          None =>
            out.push({
              row: 0,
              column: name,
              rule: "missing_column",
              message: "列不存在：" + name,
            })
          Some(c) =>
            for i in 0..<n {
              if is_missing(cell(table, i, c)) {
                out.push({
                  row: i + 1,
                  column: name,
                  rule: "required",
                  message: "必填列为空",
                })
              }
            }
        }
      Range(name, lo, hi) =>
        match col_index(table, name) {
          None =>
            out.push({
              row: 0,
              column: name,
              rule: "missing_column",
              message: "列不存在：" + name,
            })
          Some(c) =>
            for i in 0..<n {
              let s = cell(table, i, c)
              if !is_missing(s) {
                match cell_num(s) {
                  Some(v) =>
                    if v < lo || v > hi {
                      out.push({
                        row: i + 1,
                        column: name,
                        rule: "range",
                        message: "值 " +
                        v.to_string() +
                        " 超出 [" +
                        lo.to_string() +
                        ", " +
                        hi.to_string() +
                        "]",
                      })
                    }
                  None =>
                    out.push({
                      row: i + 1,
                      column: name,
                      rule: "range",
                      message: "不是数字：" + s,
                    })
                }
              }
            }
        }
      OneOf(name, allowed) =>
        match col_index(table, name) {
          None =>
            out.push({
              row: 0,
              column: name,
              rule: "missing_column",
              message: "列不存在：" + name,
            })
          Some(c) =>
            for i in 0..<n {
              let s = cell(table, i, c)
              if !is_missing(s) && !allowed.contains(s) {
                out.push({
                  row: i + 1,
                  column: name,
                  rule: "one_of",
                  message: "不在枚举内：" + s,
                })
              }
            }
        }
      Unique(name) =>
        match col_index(table, name) {
          None =>
            out.push({
              row: 0,
              column: name,
              rule: "missing_column",
              message: "列不存在：" + name,
            })
          Some(c) => {
            let seen : Array[String] = []
            for i in 0..<n {
              let s = cell(table, i, c)
              if !is_missing(s) {
                if seen.contains(s) {
                  out.push({
                    row: i + 1,
                    column: name,
                    rule: "unique",
                    message: "重复值：" + s,
                  })
                } else {
                  seen.push(s)
                }
              }
            }
          }
        }
      NonNegative(name) =>
        match col_index(table, name) {
          None =>
            out.push({
              row: 0,
              column: name,
              rule: "missing_column",
              message: "列不存在：" + name,
            })
          Some(c) =>
            for i in 0..<n {
              let s = cell(table, i, c)
              if !is_missing(s) {
                match cell_num(s) {
                  Some(v) =>
                    if v < 0.0 {
                      out.push({
                        row: i + 1,
                        column: name,
                        rule: "non_negative",
                        message: "负数：" + v.to_string(),
                      })
                    }
                  None => ()
                }
              }
            }
        }
    }
  }
  out
}

///|
/// 校验报告（人读）：通过 / 违反条数 + 前 20 条明细。
pub fn validate_report(table : CsvTable, rules : Array[Rule]) -> String {
  let vs = validate(table, rules)
  let sb = StringBuilder()
  sb.write_string(
    "数据校验：规则 " +
    rules.length().to_string() +
    " 条 → 违反 " +
    vs.length().to_string() +
    " 条\n",
  )
  for i, v in vs {
    if i < 20 {
      sb.write_string(
        "  [行 " +
        v.row.to_string() +
        "] " +
        v.column +
        " (" +
        v.rule +
        ")： " +
        v.message +
        "\n",
      )
    }
  }
  if vs.length() > 20 {
    sb.write_string(
      "  … 其余 " + (vs.length() - 20).to_string() + " 条省略\n",
    )
  }
  sb.to_string()
}
