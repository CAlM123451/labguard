// 参考范围解析的测试。

///|
test "parse_range 基本区间" {
  assert_eq(@labguard.parse_range("3.5-5.5"), Some(@labguard.Between(3.5, 5.5)))
  assert_eq(
    @labguard.parse_range("135-145"),
    Some(@labguard.Between(135.0, 145.0)),
  )
}

///|
test "parse_range 波浪号/破折号/空格写法" {
  assert_eq(@labguard.parse_range("3.5~5.5"), Some(@labguard.Between(3.5, 5.5)))
  assert_eq(
    @labguard.parse_range("3.5—5.5"),
    Some(@labguard.Between(3.5, 5.5)),
  )
  assert_eq(
    @labguard.parse_range("3.5–5.5"),
    Some(@labguard.Between(3.5, 5.5)),
  )
  assert_eq(
    @labguard.parse_range("3.5 − 5.5"),
    Some(@labguard.Between(3.5, 5.5)),
  )
  assert_eq(
    @labguard.parse_range(" 3.5 - 5.5 "),
    Some(@labguard.Between(3.5, 5.5)),
  )
}

///|
test "parse_range 上限写法" {
  assert_eq(@labguard.parse_range("<5.0"), Some(@labguard.AtMost(5.0, false)))
  assert_eq(@labguard.parse_range("<=5.0"), Some(@labguard.AtMost(5.0, true)))
  assert_eq(@labguard.parse_range("≤5.0"), Some(@labguard.AtMost(5.0, true)))
  assert_eq(
    @labguard.parse_range("< 0.04"),
    Some(@labguard.AtMost(0.04, false)),
  )
}

///|
test "parse_range 下限写法" {
  assert_eq(@labguard.parse_range(">1.0"), Some(@labguard.AtLeast(1.0, false)))
  assert_eq(@labguard.parse_range(">=1.0"), Some(@labguard.AtLeast(1.0, true)))
  assert_eq(@labguard.parse_range("≥1.0"), Some(@labguard.AtLeast(1.0, true)))
}

///|
test "parse_range 负数区间" {
  assert_eq(
    @labguard.parse_range("-1.0-2.0"),
    Some(@labguard.Between(-1.0, 2.0)),
  )
  assert_eq(@labguard.parse_range("-5--1"), Some(@labguard.Between(-5.0, -1.0)))
}

///|
test "parse_range 非法输入返回 None" {
  assert_eq(@labguard.parse_range(""), None)
  assert_eq(@labguard.parse_range("   "), None)
  assert_eq(@labguard.parse_range("abc"), None)
  assert_eq(@labguard.parse_range("5.5-3.5"), None)
  assert_eq(@labguard.parse_range("<"), None)
  assert_eq(@labguard.parse_range(">abc"), None)
  assert_eq(@labguard.parse_range("1.0-"), None)
}

///|
test "range_to_text 规范化回显" {
  assert_eq(@labguard.range_to_text(@labguard.Between(3.5, 5.5)), "3.5-5.5")
  assert_eq(@labguard.range_to_text(@labguard.Between(135.0, 145.0)), "135-145")
  assert_eq(@labguard.range_to_text(@labguard.AtMost(5.0, false)), "<5")
  assert_eq(@labguard.range_to_text(@labguard.AtMost(5.0, true)), "<=5")
  assert_eq(@labguard.range_to_text(@labguard.AtLeast(1.0, false)), ">1")
  assert_eq(@labguard.range_to_text(@labguard.AtLeast(1.0, true)), ">=1")
}

///|
test "format_number 尾零与舍入" {
  assert_eq(@labguard.format_number(5.0), "5")
  assert_eq(@labguard.format_number(3.50), "3.5")
  assert_eq(@labguard.format_number(0.1 + 0.2), "0.3")
  assert_eq(@labguard.format_number(1.234), "1.23")
  assert_eq(@labguard.format_number(60.0), "60")
}

///|
test "parse_number 支持千分位逗号" {
  assert_eq(@labguard.parse_number("1,200"), Some(1200.0))
  assert_eq(@labguard.parse_number("12,345,678"), Some(12345678.0))
  assert_eq(@labguard.parse_number("1,234.5"), Some(1234.5))
  assert_eq(@labguard.parse_number("-1,200"), Some(-1200.0))
  // 非规范分组不处理（交给 parse_double 判失败）
  assert_eq(@labguard.parse_number("1,5"), None)
  assert_eq(@labguard.parse_number("1,23"), None)
  assert_eq(@labguard.parse_number("1,23,456"), None)
}
