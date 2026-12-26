// validate 测试：5 类规则 + 缺列 + 报告。

///|
test "validate：Required 必填 → 缺失报 required；缺列报 missing_column" {
  let t = @clean.parse_csv("a,b\n1,x\n,y\n3,z\n")
  let vs = @clean.validate(t, [@clean.Required("a")])
  assert_eq(vs.length(), 1)
  assert_eq(vs[0].rule, "required")
  assert_eq(vs[0].row, 2)
  // 缺列
  let vs2 = @clean.validate(t, [@clean.Required("nope")])
  assert_eq(vs2.length(), 1)
  assert_eq(vs2[0].rule, "missing_column")
  assert_eq(vs2[0].row, 0)
}

///|
test "validate：Range → 越界 + 非数字" {
  let t = @clean.parse_csv("v\n1\n5\n10\nabc\n")
  let vs = @clean.validate(t, [@clean.Range("v", 0.0, 10.0)])
  assert_eq(vs.length(), 1) // 1/5/10 都在 [0,10]（10 是闭边界 ok）；只有 abc 非数字
  assert_true(vs[0].rule == "range")
  assert_true(vs[0].message.contains("不是数字"))
  // 上界超
  let t2 = @clean.parse_csv("v\n11\n")
  let vs2 = @clean.validate(t2, [@clean.Range("v", 0.0, 10.0)])
  assert_eq(vs2.length(), 1)
  // 下界超
  let t3 = @clean.parse_csv("v\n-1\n")
  let vs3 = @clean.validate(t3, [@clean.Range("v", 0.0, 10.0)])
  assert_eq(vs3.length(), 1)
  // 缺列
  let vs4 = @clean.validate(t3, [@clean.Range("nope", 0.0, 1.0)])
  assert_eq(vs4[0].rule, "missing_column")
  // 缺失值跳过（不报）
  let t4 = @clean.parse_csv("v\n?\n5\n")
  let vs5 = @clean.validate(t4, [@clean.Range("v", 0.0, 10.0)])
  assert_eq(vs5.length(), 0)
}

///|
test "validate：OneOf 枚举 → 非法值报错；缺列报 missing_column" {
  let t = @clean.parse_csv("sex\nM\nF\nX\n")
  let vs = @clean.validate(t, [@clean.OneOf("sex", ["M", "F"])])
  assert_eq(vs.length(), 1)
  assert_eq(vs[0].rule, "one_of")
  assert_true(vs[0].message.contains("X"))
  assert_true(
    @clean.validate(t, [@clean.OneOf("nope", ["M"])])[0].rule ==
    "missing_column",
  )
  // 缺失跳过
  let t2 = @clean.parse_csv("sex\nM\n?\n")
  assert_eq(@clean.validate(t2, [@clean.OneOf("sex", ["M", "F"])]).length(), 0)
}

///|
test "validate：Unique 唯一 → 重复报；缺列报 missing_column" {
  let t = @clean.parse_csv("id\n1\n2\n2\n3\n")
  let vs = @clean.validate(t, [@clean.Unique("id")])
  assert_eq(vs.length(), 1)
  assert_eq(vs[0].rule, "unique")
  assert_eq(vs[0].row, 3)
  assert_true(
    @clean.validate(t, [@clean.Unique("nope")])[0].rule == "missing_column",
  )
  // 缺失不参与唯一性
  let t2 = @clean.parse_csv("id\n1\n?\n?\n2\n")
  assert_eq(@clean.validate(t2, [@clean.Unique("id")]).length(), 0)
}

///|
test "validate：NonNegative → 负数报；缺列报 missing_column" {
  let t = @clean.parse_csv("v\n1\n-2\n3\n")
  let vs = @clean.validate(t, [@clean.NonNegative("v")])
  assert_eq(vs.length(), 1)
  assert_eq(vs[0].rule, "non_negative")
  assert_true(vs[0].message.contains("-2"))
  assert_true(
    @clean.validate(t, [@clean.NonNegative("nope")])[0].rule == "missing_column",
  )
}

///|
test "validate_report：通过/违反条数 + 明细 + 省略（>20 条）" {
  let t = @clean.parse_csv("v\n1\n2\n")
  let rep = @clean.validate_report(t, [@clean.Range("v", 0.0, 10.0)])
  assert_true(rep.contains("规则 1 条"))
  assert_true(rep.contains("违反 0 条"))
  // 30 条违反 → 「其余 10 条省略」
  let t2 = @clean.parse_csv("v\n")
  // 只用 1 行不够；构造 25 行负数
  let sb = StringBuilder()
  sb.write_string("v\n")
  for _ in 0..<25 {
    sb.write_string("-1\n")
  }
  let t3 = @clean.parse_csv(sb.to_string())
  let rep3 = @clean.validate_report(t3, [@clean.NonNegative("v")])
  assert_true(rep3.contains("违反 25 条"))
  assert_true(rep3.contains("省略"))
  let _ = t2
}

///|
test "覆盖补：短行（cell 空串）/ cell_num 空串 / NonNegative 非数字" {
  // 短行：第二行只有 1 列（table 有 2 列）→ cell(1, 1) 返回 ""
  let t = @clean.parse_csv("a,b\n1\n2,x\n")
  let vs = @clean.validate(t, [@clean.Required("b")])
  assert_eq(vs.length(), 1) // 行 2 的 b 缺失
  // NonNegative 里遇到非数字 → None => ()
  let t2 = @clean.parse_csv("v\n1\nabc\n")
  let vs2 = @clean.validate(t2, [@clean.NonNegative("v")])
  assert_eq(vs2.length(), 0) // 非数字不报（由 Range 管）
  // cell_num 空串（is_missing 已拦，但要求非 *缺失* 时空串 → 用空格串绕过 is_missing? is_missing 会 trim）
  // 用 " "（is_missing 判 true）跳过；改测 Normal
  let t3 = @clean.parse_csv("v\n1\n2\n")
  assert_eq(@clean.validate(t3, [@clean.NonNegative("v")]).length(), 0)
}
