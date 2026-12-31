// 判定逻辑测试。

///|
test "judge_value 区间边界" {
  let r = @labguard.Between(3.5, 5.5)
  assert_eq(@labguard.judge_value(3.49, r), @labguard.LowN)
  assert_eq(@labguard.judge_value(3.5, r), @labguard.NormalN)
  assert_eq(@labguard.judge_value(4.0, r), @labguard.NormalN)
  assert_eq(@labguard.judge_value(5.5, r), @labguard.NormalN)
  assert_eq(@labguard.judge_value(5.51, r), @labguard.HighN)
}

///|
test "judge_value 上限写法" {
  // x < 5.0：5.0 本身不算正常
  let strict = @labguard.AtMost(5.0, false)
  assert_eq(@labguard.judge_value(4.99, strict), @labguard.NormalN)
  assert_eq(@labguard.judge_value(5.0, strict), @labguard.HighN)
  // x <= 5.0：5.0 算正常
  let loose = @labguard.AtMost(5.0, true)
  assert_eq(@labguard.judge_value(5.0, loose), @labguard.NormalN)
  assert_eq(@labguard.judge_value(5.01, loose), @labguard.HighN)
}

///|
test "judge_value 下限写法" {
  // x > 1.0：1.0 本身不算正常
  let strict = @labguard.AtLeast(1.0, false)
  assert_eq(@labguard.judge_value(1.0, strict), @labguard.LowN)
  assert_eq(@labguard.judge_value(1.01, strict), @labguard.NormalN)
  // x >= 1.0：1.0 算正常
  let loose = @labguard.AtLeast(1.0, true)
  assert_eq(@labguard.judge_value(1.0, loose), @labguard.NormalN)
  assert_eq(@labguard.judge_value(0.99, loose), @labguard.LowN)
}

///|
test "judge_item 正常与异常" {
  let ok : @labguard.LabItem = {
    name: "血钾",
    value: "4.2",
    unit: "mmol/L",
    range: "3.5-5.5",
  }
  match @labguard.judge_item(ok) {
    Some(j) => assert_eq(j.level, @labguard.NormalN)
    None => fail("应当可判定")
  }
  let low : @labguard.LabItem = {
    name: "血红蛋白",
    value: "92",
    unit: "g/L",
    range: "130-175",
  }
  match @labguard.judge_item(low) {
    Some(j) => assert_eq(j.level, @labguard.LowN)
    None => fail("应当可判定")
  }
  let high : @labguard.LabItem = {
    name: "血糖",
    value: "12.6",
    unit: "mmol/L",
    range: "3.9-6.1",
  }
  match @labguard.judge_item(high) {
    Some(j) => assert_eq(j.level, @labguard.HighN)
    None => fail("应当可判定")
  }
}

///|
test "judge_item 无法解析时返回 None" {
  let bad_value : @labguard.LabItem = {
    name: "血钾",
    value: "待复查",
    unit: "mmol/L",
    range: "3.5-5.5",
  }
  assert_eq(@labguard.judge_item(bad_value), None)
  let bad_range : @labguard.LabItem = {
    name: "血钾",
    value: "4.2",
    unit: "mmol/L",
    range: "见报告",
  }
  assert_eq(@labguard.judge_item(bad_range), None)
  let bad_decimal : @labguard.LabItem = {
    name: "血钾",
    value: "1,234.5.6",
    unit: "mmol/L",
    range: "3.5-5.5",
  }
  assert_eq(@labguard.judge_item(bad_decimal), None)
}

///|
test "level_text 与 level_arrow" {
  assert_eq(@labguard.level_text(@labguard.LowN), "低")
  assert_eq(@labguard.level_text(@labguard.NormalN), "正常")
  assert_eq(@labguard.level_text(@labguard.HighN), "高")
  assert_eq(@labguard.level_arrow(@labguard.LowN), "↓")
  assert_eq(@labguard.level_arrow(@labguard.NormalN), "")
  assert_eq(@labguard.level_arrow(@labguard.HighN), "↑")
}
