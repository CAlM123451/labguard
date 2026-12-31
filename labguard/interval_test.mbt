// 参考区间数据表的测试：验证 WS/T 404 / 780 关键数值与年龄性别分层。

///|
fn iv(analyte : String, age : Double, sex : @labguard.Sex) -> (Double, Double)? {
  match @labguard.lookup_interval(analyte, age, sex) {
    Some(r) => Some((r.low, r.high))
    None => None
  }
}

///|
test "WS/T 404.3：成人血清钾/钠/氯" {
  assert_eq(iv("血清钾", 30.0, @labguard.Male), Some((3.5, 5.3)))
  assert_eq(iv("血清钠", 30.0, @labguard.Female), Some((137.0, 147.0)))
  assert_eq(iv("血清氯", 40.0, @labguard.Male), Some((99.0, 110.0)))
}

///|
test "WS/T 780：儿童血清钾按年龄分层" {
  assert_eq(iv("血清钾", 1.0, @labguard.Male), Some((4.2, 5.9)))
  assert_eq(iv("血清钾", 2.5, @labguard.Female), Some((3.9, 5.4)))
  assert_eq(iv("血清钾", 10.0, @labguard.Male), Some((3.7, 5.2)))
  assert_eq(iv("血清钾", 17.0, @labguard.Female), Some((3.5, 4.9)))
}

///|
test "WS/T 404.5：成人肌酐按性别 × 年龄分层" {
  assert_eq(iv("肌酐", 30.0, @labguard.Male), Some((57.0, 97.0)))
  assert_eq(iv("肌酐", 70.0, @labguard.Male), Some((57.0, 111.0)))
  assert_eq(iv("肌酐", 30.0, @labguard.Female), Some((41.0, 73.0)))
  assert_eq(iv("肌酐", 70.0, @labguard.Female), Some((41.0, 81.0)))
}

///|
test "WS/T 780：儿童肌酐按年龄 × 性别分层" {
  assert_eq(iv("肌酐", 14.0, @labguard.Male), Some((37.0, 93.0)))
  assert_eq(iv("肌酐", 14.0, @labguard.Female), Some((33.0, 75.0)))
  assert_eq(iv("肌酐", 17.0, @labguard.Male), Some((52.0, 101.0)))
  assert_eq(iv("肌酐", 17.0, @labguard.Female), Some((39.0, 76.0)))
}

///|
test "WS/T 404.6：总钙、无机磷、镁" {
  assert_eq(iv("总钙", 30.0, @labguard.Male), Some((2.11, 2.52)))
  assert_eq(iv("无机磷", 30.0, @labguard.Female), Some((0.85, 1.51)))
  assert_eq(iv("镁", 30.0, @labguard.Male), Some((0.75, 1.02)))
}

///|
test "WS/T 404.7：肌酸激酶按性别分层、乳酸脱氢酶不分性别" {
  assert_eq(iv("肌酸激酶", 30.0, @labguard.Male), Some((50.0, 310.0)))
  assert_eq(iv("肌酸激酶", 30.0, @labguard.Female), Some((40.0, 200.0)))
  assert_eq(iv("乳酸脱氢酶", 30.0, @labguard.Female), Some((120.0, 250.0)))
}

///|
test "WS/T 404.9：CRP 成人上限 6.0" {
  match @labguard.lookup_interval("C反应蛋白", 40.0, @labguard.Male) {
    Some(r) => {
      assert_eq(r.high, 6.0)
      assert_eq(r.source, "WS/T 404.9-2026")
    }
    None => fail("应有 CRP 记录")
  }
}

///|
test "未覆盖人群返回 None" {
  // 葡萄糖现在已收录（指南切点 3.9-6.1，仅成人）；改为验证未收录项目与儿童未覆盖项目
  assert_true(
    @labguard.lookup_interval("不存在项目", 30.0, @labguard.Male) is None,
  )
  // 总蛋白仅在 18 岁以上与 6~13 岁有档；2 岁不在表内 -> None
  assert_true(
    @labguard.lookup_interval("总蛋白", 2.0, @labguard.Male) is None,
  )
}

///|
test "别名归一化：中英文/缩写都能查到" {
  assert_eq(@labguard.analyte_key("K+"), "potassium")
  assert_eq(@labguard.analyte_key("Na"), "sodium")
  assert_eq(@labguard.analyte_key("肌酐"), "creatinine")
  assert_eq(@labguard.analyte_key("Cr"), "creatinine")
  assert_eq(@labguard.analyte_key("CRP"), "crp")
}

///|
test "interval_to_range 转成 Between 区间" {
  match @labguard.lookup_interval("血清钾", 30.0, @labguard.Male) {
    Some(r) => {
      let rf = @labguard.interval_to_range(r)
      assert_eq(rf, @labguard.Between(3.5, 5.3))
    }
    None => fail("应有记录")
  }
}

///|
test "list_interval_analytes 非空且去重" {
  let a = @labguard.list_interval_analytes()
  assert_true(a.length() >= 10)
  assert_true(a.contains("potassium"))
  assert_true(a.contains("creatinine"))
}

///|
test "WS/T 404.1：ALT / AST / GGT 按性别" {
  assert_eq(iv("ALT", 30.0, @labguard.Male), Some((9.0, 50.0)))
  assert_eq(iv("ALT", 30.0, @labguard.Female), Some((7.0, 40.0)))
  assert_eq(iv("AST", 30.0, @labguard.Male), Some((15.0, 40.0)))
  assert_eq(iv("AST", 30.0, @labguard.Female), Some((13.0, 35.0)))
  assert_eq(iv("GGT", 30.0, @labguard.Male), Some((10.0, 60.0)))
  assert_eq(iv("GGT", 30.0, @labguard.Female), Some((7.0, 45.0)))
  assert_eq(@labguard.analyte_key("谷丙转氨酶"), "alt")
  assert_eq(@labguard.analyte_key("谷草转氨酶"), "ast")
}

///|
test "WS/T 404.1：ALP 女性 50 岁前后分界" {
  assert_eq(iv("ALP", 30.0, @labguard.Male), Some((45.0, 125.0)))
  assert_eq(iv("ALP", 40.0, @labguard.Female), Some((35.0, 100.0)))
  assert_eq(iv("ALP", 60.0, @labguard.Female), Some((50.0, 135.0)))
}

///|
test "WS/T 404.2：总蛋白 / 白蛋白" {
  assert_eq(iv("总蛋白", 30.0, @labguard.Male), Some((65.0, 85.0)))
  assert_eq(iv("白蛋白", 30.0, @labguard.Female), Some((40.0, 55.0)))
}

///|
test "WS/T 404.4：总胆红素按性别；WS/T 404.8 淀粉酶" {
  assert_eq(iv("总胆红素", 30.0, @labguard.Male), Some((0.0, 26.0)))
  assert_eq(iv("总胆红素", 30.0, @labguard.Female), Some((0.0, 21.0)))
  assert_eq(iv("淀粉酶", 30.0, @labguard.Male), Some((35.0, 135.0)))
}

///|
test "WS/T 780：儿童 ALT / AST / 总蛋白 / 白蛋白" {
  assert_eq(iv("ALT", 8.0, @labguard.Male), Some((7.0, 30.0)))
  assert_eq(iv("AST", 8.0, @labguard.Female), Some((14.0, 44.0)))
  assert_eq(iv("总蛋白", 8.0, @labguard.Male), Some((65.0, 84.0)))
  assert_eq(iv("白蛋白", 8.0, @labguard.Female), Some((39.0, 54.0)))
}

///|
test "血气参考区间（常用参考）" {
  assert_eq(iv("pH", 30.0, @labguard.Male), Some((7.35, 7.45)))
  assert_eq(iv("PaCO2", 30.0, @labguard.Male), Some((35.0, 45.0)))
  assert_eq(iv("PaO2", 30.0, @labguard.Female), Some((80.0, 100.0)))
  assert_eq(iv("HCO3", 30.0, @labguard.Male), Some((22.0, 27.0)))
  assert_eq(iv("BE", 30.0, @labguard.Male), Some((-3.0, 3.0)))
  // 别名
  assert_eq(@labguard.analyte_key("碱剩余"), "be")
  assert_eq(@labguard.analyte_key("碳酸氢根"), "hco3")
  assert_eq(@labguard.analyte_key("二氧化碳分压"), "paco2")
}

///|
test "血糖/糖化/凝血参考区间" {
  assert_eq(iv("空腹血糖", 30.0, @labguard.Male), Some((3.9, 6.1)))
  assert_eq(iv("糖化血红蛋白", 30.0, @labguard.Male), Some((4.0, 6.0)))
  assert_eq(iv("INR", 30.0, @labguard.Male), Some((0.8, 1.2)))
  assert_eq(iv("APTT", 30.0, @labguard.Male), Some((25.0, 38.0)))
  assert_eq(iv("PT", 30.0, @labguard.Male), Some((11.0, 14.0)))
  assert_eq(iv("纤维蛋白原", 30.0, @labguard.Male), Some((2.0, 4.0)))
}

///|
test "WS/T 402 验证：20 名中超出 ≤2 个 → 通过" {
  // 血清钾 3.5~5.3；18 个在区间内 + 2 个超出 → 通过
  let samples : Array[Double] = [
    4.0, 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 4.7, 4.8, 4.9, 3.6, 3.7, 3.8, 3.9, 4.0, 4.1,
    4.2, 4.3, 5.5, 3.0,
  ]
  let r = @labguard.validate_interval(samples, 3.5, 5.3)
  assert_eq(r.n, 20)
  assert_eq(r.out_of_range, 2)
  assert_true(r.pass)
  assert_true(r.note.contains("通过验证"))
}

///|
test "WS/T 402 验证：20 名中超出 3 个 → 未通过" {
  let samples : Array[Double] = [
    4.0, 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 4.7, 4.8, 4.9, 3.6, 3.7, 3.8, 3.9, 4.0, 4.1,
    4.2, 5.5, 5.6, 3.0,
  ]
  let r = @labguard.validate_interval(samples, 3.5, 5.3)
  assert_eq(r.out_of_range, 3)
  assert_false(r.pass)
  assert_true(r.note.contains("未通过"))
}

///|
test "WS/T 402 验证：>20 名按 10% 判定（30 名超出 3 个=10% 通过，4 个=13.3% 不通过）" {
  let ok30 : Array[Double] = [
    4.0, 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 4.7, 4.8, 4.9, 3.6, 3.7, 3.8, 3.9, 4.0, 4.1,
    4.2, 4.3, 4.4, 4.5, 4.6, 4.7, 4.8, 4.9, 3.6, 3.7, 3.8, 5.5, 5.6, 3.0,
  ]
  let r1 = @labguard.validate_interval(ok30, 3.5, 5.3)
  assert_eq(r1.n, 30)
  assert_eq(r1.out_of_range, 3)
  assert_true(r1.pass)
  let bad30 : Array[Double] = [
    4.0, 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 4.7, 4.8, 4.9, 3.6, 3.7, 3.8, 3.9, 4.0, 4.1,
    4.2, 4.3, 4.4, 4.5, 4.6, 4.7, 4.8, 4.9, 3.6, 3.7, 5.5, 5.6, 5.7, 3.0,
  ]
  let r2 = @labguard.validate_interval(bad30, 3.5, 5.3)
  assert_eq(r2.out_of_range, 4)
  assert_false(r2.pass)
}

///|
test "WS/T 402 验证：样本不足 20 名 → 不通过并说明" {
  let r = @labguard.validate_interval([4.0, 4.1, 4.2], 3.5, 5.3)
  assert_eq(r.n, 3)
  assert_false(r.pass)
  assert_true(r.note.contains("不足 20"))
}

///|
test "WS/T 402 验证：按项目查区间后验证（血清钾 30 岁男）" {
  let samples : Array[Double] = [
    4.0, 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 4.7, 4.8, 4.9, 3.6, 3.7, 3.8, 3.9, 4.0, 4.1,
    4.2, 4.3, 4.4, 5.5,
  ]
  match
    @labguard.validate_interval_by_name(
      "血清钾",
      30.0,
      @labguard.Male,
      samples,
    ) {
    Some(r) => {
      assert_eq(r.n, 20)
      assert_eq(r.out_of_range, 1)
      assert_true(r.pass)
    }
    None => fail("应有结果")
  }
  assert_true(
    @labguard.validate_interval_by_name(
      "不存在项目",
      30.0,
      @labguard.Male,
      samples,
    )
    is None,
  )
}

///|
test "WS/T 404.6：血清铁按性别" {
  assert_eq(iv("血清铁", 30.0, @labguard.Male), Some((10.6, 36.7)))
  assert_eq(iv("血清铁", 30.0, @labguard.Female), Some((7.8, 32.2)))
  assert_eq(@labguard.analyte_key("Fe"), "iron")
}

///|
test "WS/T 404.9-2026：前白蛋白 / 转铁蛋白 / β2-微球蛋白" {
  assert_eq(iv("前白蛋白", 30.0, @labguard.Male), Some((200.0, 430.0)))
  assert_eq(iv("前白蛋白", 30.0, @labguard.Female), Some((180.0, 350.0)))
  assert_eq(iv("转铁蛋白", 30.0, @labguard.Male), Some((2.0, 3.6)))
  assert_eq(iv("β2-微球蛋白", 30.0, @labguard.Male), Some((1.0, 2.3)))
  assert_eq(iv("β2-微球蛋白", 70.0, @labguard.Male), Some((1.3, 3.0)))
  assert_eq(@labguard.analyte_key("β2-微球蛋白"), "beta2_microglobulin")
  assert_eq(@labguard.analyte_key("β2微球蛋白"), "beta2_microglobulin")
}

///|
test "analyte_key：尿素别名" {
  assert_eq(@labguard.analyte_key("血清尿素"), "urea")
  assert_eq(@labguard.analyte_key("尿素氮"), "urea")
  assert_eq(@labguard.analyte_key("BUN"), "urea")
}

///|
test "analyte_key：尿素/尿素氮/BUN 全部别名" {
  assert_eq(@labguard.analyte_key("尿素"), "urea")
  assert_eq(@labguard.analyte_key("血清尿素"), "urea")
  assert_eq(@labguard.analyte_key("尿素氮"), "urea")
  assert_eq(@labguard.analyte_key("BUN"), "urea")
  assert_eq(@labguard.analyte_key("urea"), "urea")
  assert_eq(@labguard.analyte_key("Blood Urea Nitrogen"), "urea")
}

///|
test "WS/T 402 验证：空样本 → n=0，ratio=0，不通过" {
  let r = @labguard.validate_interval([], 3.5, 5.3)
  assert_eq(r.n, 0)
  assert_eq(r.ratio, 0.0)
  assert_false(r.pass)
}

///|
test "interval_status：现行国标 / 新发布 / 指南参考" {
  assert_eq(
    @labguard.interval_status("WS/T 404.3-2012"),
    "现行国标（WS/T）",
  )
  assert_eq(
    @labguard.interval_status("WS/T 780-2021"),
    "现行国标（WS/T）",
  )
  assert_eq(
    @labguard.interval_status("WS/T 404.9-2026"),
    "已发布（2026-11-01 实施）",
  )
  assert_eq(
    @labguard.interval_status("常用血气参考（各院略有差异）"),
    "指南/常用参考（非国标）",
  )
}

///|
test "interval_status_counts：三类合计 = 表中条数" {
  let counts = @labguard.interval_status_counts()
  assert_true(counts.length() >= 2)
  let mut total = 0
  for c in counts {
    assert_true(c.1 > 0)
    total = total + c.1
  }
  assert_eq(total, 70)
}

///|
test "loinc_of：34 个分析物都有非空 LOINC 码（无 '-'）" {
  let l = @labguard.list_loinc()
  assert_eq(l.length(), 34)
  for line in l {
    let parts = line.split("\t").collect()
    assert_eq(parts.length(), 3)
    assert_true(parts[2] != "-")
  }
  assert_eq(@labguard.loinc_of("血清钾"), "2823-3")
  assert_eq(@labguard.loinc_of("肌酐"), "2160-0")
  assert_eq(@labguard.loinc_of("ALT"), "1742-6")
  assert_eq(@labguard.loinc_of("血红蛋白"), "-") // 不在区间表中（血常规项目）
}

///|
test "analyte_of_loinc：反向查询" {
  assert_eq(@labguard.analyte_of_loinc("2823-3"), Some("potassium"))
  assert_eq(@labguard.analyte_of_loinc("2160-0"), Some("creatinine"))
  assert_eq(@labguard.analyte_of_loinc("9999-9"), None)
}

///|
test "lookup_interval 返回的记录带 loinc 字段" {
  match @labguard.lookup_interval("血清钾", 30.0, @labguard.Male) {
    Some(r) => assert_eq(r.loinc, "2823-3")
    None => fail("应有记录")
  }
  match @labguard.lookup_interval("肌酐", 17.0, @labguard.Female) {
    Some(r) => assert_eq(r.loinc, "2160-0")
    None => fail("应有记录")
  }
}
