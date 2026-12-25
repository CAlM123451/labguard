// 检验结果文本输入解析。

///|
/// 输入文件格式：每行一条检验结果，字段用 `|` 或制表符分隔：
/// `名称 | 数值 | 单位 | 参考范围`。空行与 `#` 开头的注释行忽略。
/// 也接受 `名称,数值,单位,参考范围` 逗号分隔写法（四列）。
fn split_fields(line : String) -> Array[String] {
  let delimiter = if line.contains("|") {
    "|"
  } else if line.contains("\t") {
    "\t"
  } else {
    ","
  }
  line.split(delimiter).map(fn(s) { s.trim().to_owned() }).collect()
}

///|
pub fn parse_items(text : String) -> Array[LabItem] {
  let items : Array[LabItem] = []
  // 去掉可能存在的 UTF-8 BOM。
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
    let fields = split_fields(line)
    if fields.length() < 2 {
      continue
    }
    let name = fields[0]
    let value = fields[1]
    let unit = if fields.length() >= 3 { fields[2] } else { "" }
    let range = if fields.length() >= 4 { fields[3] } else { "" }
    items.push(LabItem::{ name, value, unit, range, })
  }
  items
}
