// 检验结果文本输入解析的测试。

///|
test "parse_items 解析竖线分隔" {
  let text = "# 注释\n血钾 | 6.8 | mmol/L | 3.5-5.5\n\n血钠 | 140 | mmol/L | 137-147\n"
  let items = @labguard.parse_items(text)
  assert_eq(items.length(), 2)
  assert_eq(items[0].name, "血钾")
  assert_eq(items[0].value, "6.8")
  assert_eq(items[0].unit, "mmol/L")
  assert_eq(items[0].range, "3.5-5.5")
  assert_eq(items[1].name, "血钠")
}

///|
test "parse_items 解析 Tab 与逗号分隔" {
  let tab_text = "血红蛋白\t92\tg/L\t130-175\n"
  let tab_items = @labguard.parse_items(tab_text)
  assert_eq(tab_items.length(), 1)
  assert_eq(tab_items[0].name, "血红蛋白")
  assert_eq(tab_items[0].range, "130-175")
  let csv_text = "血糖,5.2,mmol/L,3.9-6.1\n"
  let csv_items = @labguard.parse_items(csv_text)
  assert_eq(csv_items.length(), 1)
  assert_eq(csv_items[0].value, "5.2")
  assert_eq(csv_items[0].unit, "mmol/L")
}

///|
test "parse_items 缺列时补空单位与范围" {
  let items = @labguard.parse_items("C反应蛋白 | 12\n")
  assert_eq(items.length(), 1)
  assert_eq(items[0].unit, "")
  assert_eq(items[0].range, "")
}

///|
test "parse_items 忽略空行与单列行" {
  let items = @labguard.parse_items(
    "\n\n孤立一行\n血钾 | 4.0 | mmol/L | 3.5-5.5\n",
  )
  assert_eq(items.length(), 1)
  assert_eq(items[0].name, "血钾")
}

///|
test "parse_items 去 BOM 与首尾空白" {
  let items = @labguard.parse_items("\u{FEFF}血钾 | 4.0 | mmol/L | 3.5-5.5\n")
  assert_eq(items.length(), 1)
  assert_eq(items[0].name, "血钾")
}
