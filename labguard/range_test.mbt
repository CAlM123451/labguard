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
  // 多点、空小数和尾随垃圾必须整体拒绝，不能清洗成合法前缀。
  assert_eq(@labguard.parse_number("1,234.5.6"), None)
  assert_eq(@labguard.parse_number("1,234."), None)
  assert_eq(@labguard.parse_number("1,234.5x"), None)
}

///|
test "全角符号归一化：＜ ＞ ． 与全角空格" {
  assert_eq(@labguard.parse_range("＜5.0"), Some(@labguard.AtMost(5.0, false)))
  assert_eq(
    @labguard.parse_range("＞1.0"),
    Some(@labguard.AtLeast(1.0, false)),
  )
  assert_eq(
    @labguard.parse_range("＜＝5.0"),
    Some(@labguard.AtMost(5.0, true)),
  )
  // 2026-12-30：全角 ASCII 统一归一化（BUGS_FOUND #34）——旧版只认 ＜ ＞ ．＝，
  // `3．5－5．5`（全角连字符）解析失败；现在全角 ．与－ 都转半角 → 正常区间。
  assert_eq(
    @labguard.parse_range("3．5－5．5"),
    Some(@labguard.Between(3.5, 5.5)),
  )
  assert_eq(
    @labguard.parse_range("３．５～５．５"),
    Some(@labguard.Between(3.5, 5.5)),
  )
  // 全角空格被去掉
  assert_eq(
    @labguard.parse_range(" 3.5 - 5.5 "),
    Some(@labguard.Between(3.5, 5.5)),
  )
}

///|
test "千分位边界：带正号、尾部分组、非 3 位分组" {
  assert_eq(@labguard.parse_number("+1,200"), Some(1200.0))
  assert_eq(@labguard.parse_number("1,234.50"), Some(1234.5))
  assert_eq(@labguard.parse_number("123,456").map(fn(x) { x }), Some(123456.0))
  assert_eq(@labguard.parse_number("1,2345"), None)
  assert_eq(@labguard.parse_number(",234"), None)
}

///|
test "range_to_text 与 format_number 的边界" {
  // 上下限相等（low == high）允许，区间退化为一点
  assert_eq(@labguard.parse_range("5-5"), Some(@labguard.Between(5.0, 5.0)))
  assert_eq(@labguard.range_to_text(@labguard.Between(5.0, 5.0)), "5-5")
  // 负零 / 大数格式化
  assert_eq(@labguard.format_number(0.0), "0")
  assert_eq(@labguard.format_number(1234567.0), "1234567")
}

///|
test "parse_range 空字符串与非法比较符" {
  assert_eq(@labguard.parse_range(""), None)
  assert_eq(@labguard.parse_range("   "), None)
  assert_eq(@labguard.parse_range("<"), None)
  assert_eq(@labguard.parse_range(">="), None)
  assert_eq(@labguard.parse_range("<="), None)
}

///|
test "parse_number 边界：NaN / 非数字 / 千分位非法分组（覆盖各 return 分支）" {
  assert_eq(@labguard.parse_number("NaN"), None)
  assert_eq(@labguard.parse_number("abc"), None)
  // 千分位非规范：第一组 4 位、尾组不是 3 位、含字母
  assert_eq(@labguard.parse_number("1234,567"), None)
  assert_eq(@labguard.parse_number("1,2345"), None)
  assert_eq(@labguard.parse_number("1,23a"), None)
  // 只有小数点、没有逗号 → 走 "无逗号" 分支
  assert_eq(@labguard.parse_number("3.5"), Some(3.5))
  // 无符号 + 前导零
  assert_eq(@labguard.parse_number("007"), Some(7.0))
}

///|
test "format_number 整数/大数（无小数分支）" {
  assert_eq(@labguard.format_number(1234567.0), "1234567")
  assert_eq(@labguard.format_number(-5.0), "-5")
}

///|
test "千分位：非数字开头分组 / 3 段高位为空 / 4 段负数 low>high / 非法段" {
  // "a1,234" → first="a1" 首字符非数字 → return s（96）
  assert_eq(@labguard.parse_number("a1,234"), None)
  // "-1-" → split("-") = ["", "1", ""] 3 段且 parts[2] 空 → 166 分支
  assert_eq(@labguard.parse_range("-1-"), None)
  // "-1--5" → 4 段 low=-1 high=-5（low>high）→ 191
  assert_eq(@labguard.parse_range("-1--5"), None)
  // "-1-abc" → 3 段 high 非数字 → 178
  assert_eq(@labguard.parse_range("-1-abc"), None)
  // "-2--x" → 4 段 high 非数字 → 193
  assert_eq(@labguard.parse_range("-2--x"), None)
}
