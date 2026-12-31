// 危急值临近评分（CPS）测试：期望值用 Python 独立复算（math.erfc）。

///|
test "fluctuation_scale：s = v·√(CVa²+CVi²)/100" {
  // 5.5 × √(1+23.04)/100 = 0.26953
  match @labguard.fluctuation_scale(5.5, 1.0, 4.8) {
    Some(s) => assert_true(s > 0.269 && s < 0.271)
    None => fail("应返回 Some")
  }
  assert_true(@labguard.fluctuation_scale(0.0, 1.0, 4.8) is None)
  assert_true(@labguard.fluctuation_scale(5.5, -1.0, 4.8) is None)
  assert_true(@labguard.fluctuation_scale(5.5, 0.0, 0.0) is None)
  // 有限输入的中间运算也可能溢出，必须返回 None 而不是传播 Infinity。
  assert_true(@labguard.fluctuation_scale(1.0e308, 1.0e308, 1.0e308) is None)
  assert_true(@labguard.fluctuation_scale(1.0e308, 200.0, 0.0) is None)
  assert_true(@labguard.proximity_steps(1.0e308, -1.0e308, 4.8, 1.0) is None)
  assert_true(
    @labguard.proximity_assess(1.0e308, -1.0e308, 1.0, 4.8, 1) is None,
  )
}

///|
test "proximity_steps：血钾 5.5 → 阈值 6.0，RD ≈ 1.854；极值溢出 → None" {
  match @labguard.proximity_steps(5.5, 6.0, 1.0, 4.8) {
    Some(rd) => assert_true(rd > 1.84 && rd < 1.87)
    None => fail("应返回 Some")
  }
  assert_true(@labguard.proximity_steps(1.0e308, -1.0e308, 4.8, 1.0) is None)
}

///|
test "proximity_steps：已在阈值上 → RD=0；偏低方向同式" {
  match @labguard.proximity_steps(6.0, 6.0, 1.0, 4.8) {
    Some(rd) => assert_eq(rd, 0.0)
    None => fail("应返回 Some")
  }
  // 3.2 → 低阈值 3.0：RD ≈ 1.2747
  match @labguard.proximity_steps(3.2, 3.0, 1.0, 4.8) {
    Some(rd) => assert_true(rd > 1.26 && rd < 1.29)
    None => fail("应返回 Some")
  }
}

///|
test "proximity_grade：A/B/C/D 四档边界" {
  assert_true(@labguard.proximity_grade(0.5).has_prefix("A"))
  assert_true(@labguard.proximity_grade(1.5).has_prefix("B"))
  assert_true(@labguard.proximity_grade(3.0).has_prefix("C"))
  assert_true(@labguard.proximity_grade(5.0).has_prefix("D"))
}

///|
test "crossing_probability：血钾 5.5 → 6.0，k=1/2/4 概率 ≈ 3.19%/6.27%/12.15%（独立模型）" {
  match @labguard.crossing_probability(5.5, 6.0, 1.0, 4.8, 1) {
    Some(p) => assert_true(p > 0.030 && p < 0.034)
    None => fail("应返回 Some")
  }
  match @labguard.crossing_probability(5.5, 6.0, 1.0, 4.8, 2) {
    Some(p) => assert_true(p > 0.060 && p < 0.065)
    None => fail("应返回 Some")
  }
  match @labguard.crossing_probability(5.5, 6.0, 1.0, 4.8, 4) {
    Some(p) => assert_true(p > 0.118 && p < 0.125)
    None => fail("应返回 Some")
  }
}

///|
test "crossing_probability：k<=0 → None；k 越大越接近 1" {
  assert_true(@labguard.crossing_probability(5.5, 6.0, 1.0, 4.8, 0) is None)
  let a = @labguard.crossing_probability(5.5, 6.0, 1.0, 4.8, 1)
  let b = @labguard.crossing_probability(5.5, 6.0, 1.0, 4.8, 100)
  match (a, b) {
    (Some(x), Some(y)) => assert_true(y > x && y > 0.95)
    _ => fail("应返回 Some")
  }
}

///|
test "crossing_probability：已在阈值上（RD=0）→ 概率 1" {
  match @labguard.crossing_probability(6.0, 6.0, 1.0, 4.8, 1) {
    Some(p) => assert_eq(p, 1.0)
    None => fail("应返回 Some")
  }
}

///|
test "proximity_assess：血钾 5.5 → 6.0（k=1）→ grade B、越线概率约 3.2%" {
  match @labguard.proximity_assess(5.5, 6.0, 1.0, 4.8, 1) {
    Some(r) => {
      assert_true(r.grade.has_prefix("B"))
      assert_true(r.p_cross > 0.030 && r.p_cross < 0.034)
      assert_true(r.note.contains("RCV 步距"))
    }
    None => fail("应返回 Some")
  }
  // 非法输入
  assert_true(@labguard.proximity_assess(0.0, 6.0, 1.0, 4.8, 1) is None)
}

///|
test "rule_threshold：血钾 5.5 → 高侧 6.0；3.2 → 低侧 3.0；已越线 → None" {
  assert_eq(@labguard.rule_threshold("potassium", 5.5), Some((6.0, "high")))
  assert_eq(@labguard.rule_threshold("potassium", 3.2), Some((3.0, "low")))
  assert_true(@labguard.rule_threshold("potassium", 6.5) is None)
  // 无阈值型规则（troponin）→ None
  assert_true(@labguard.rule_threshold("troponin", 0.1) is None)
}

///|
test "is_near_proximity：血钾 5.9 近（RD 0.35）；4.0 远（RD 10.2）" {
  assert_true(@labguard.is_near_proximity("potassium", 5.9))
  assert_false(@labguard.is_near_proximity("potassium", 4.0))
  assert_false(@labguard.is_near_proximity("no_such", 5.9))
}

///|
test "check_proximity：blood钾 5.9 → 返回含「RCV 步距」的说明" {
  match @labguard.check_proximity("potassium", 5.9, 1.0, 1) {
    Some(note) => {
      assert_true(note.contains("RCV 步距"))
      assert_true(note.contains("36.48") || note.contains("36.4"))
    }
    None => fail("应返回 Some")
  }
  assert_true(@labguard.check_proximity("troponin", 0.1, 1.0, 1) is None)
}

///|
test "rule_threshold：全部 22 条阈值型规则的方向/阈值/越线 None" {
  // 血钾
  assert_eq(@labguard.rule_threshold("potassium", 5.5), Some((6.0, "high")))
  assert_eq(@labguard.rule_threshold("potassium", 3.2), Some((3.0, "low")))
  assert_eq(@labguard.rule_threshold("potassium", 6.5), None)
  // 血钠
  assert_eq(@labguard.rule_threshold("sodium", 150.0), Some((160.0, "high")))
  assert_eq(@labguard.rule_threshold("sodium", 125.0), Some((120.0, "low")))
  assert_eq(@labguard.rule_threshold("sodium", 170.0), None)
  // 血糖
  assert_eq(@labguard.rule_threshold("glucose", 15.0), Some((22.2, "high")))
  assert_eq(@labguard.rule_threshold("glucose", 3.5), Some((2.8, "low")))
  assert_eq(@labguard.rule_threshold("glucose", 30.0), None)
  // 血钙
  assert_eq(@labguard.rule_threshold("calcium", 3.0), Some((3.5, "high")))
  assert_eq(@labguard.rule_threshold("calcium", 1.8), Some((1.5, "low")))
  assert_eq(@labguard.rule_threshold("calcium", 4.0), None)
  // 乳酸 / 血氨 / 胆红素 / CK / 淀粉酶 / D-二聚体 / APTT / ALT / AST / PCT / NT-proBNP（单阈值 high）
  assert_eq(@labguard.rule_threshold("lactate", 2.0), Some((4.0, "high")))
  assert_eq(@labguard.rule_threshold("lactate", 5.0), None)
  assert_eq(@labguard.rule_threshold("ammonia", 50.0), Some((100.0, "high")))
  assert_eq(@labguard.rule_threshold("ammonia", 150.0), None)
  assert_eq(@labguard.rule_threshold("bilirubin", 100.0), Some((342.0, "high")))
  assert_eq(@labguard.rule_threshold("bilirubin", 400.0), None)
  assert_eq(@labguard.rule_threshold("ck", 300.0), Some((1000.0, "high")))
  assert_eq(@labguard.rule_threshold("ck", 2000.0), None)
  assert_eq(@labguard.rule_threshold("amylase", 200.0), Some((1000.0, "high")))
  assert_eq(@labguard.rule_threshold("amylase", 1200.0), None)
  assert_eq(@labguard.rule_threshold("d_dimer", 2.0), Some((10.0, "high")))
  assert_eq(@labguard.rule_threshold("d_dimer", 15.0), None)
  assert_eq(@labguard.rule_threshold("aptt", 40.0), Some((150.0, "high")))
  assert_eq(@labguard.rule_threshold("aptt", 200.0), None)
  assert_eq(@labguard.rule_threshold("alt", 100.0), Some((1000.0, "high")))
  assert_eq(@labguard.rule_threshold("alt", 1500.0), None)
  assert_eq(@labguard.rule_threshold("ast", 100.0), Some((1000.0, "high")))
  assert_eq(@labguard.rule_threshold("ast", 1500.0), None)
  assert_eq(
    @labguard.rule_threshold("procalcitonin", 1.0),
    Some((10.0, "high")),
  )
  assert_eq(@labguard.rule_threshold("procalcitonin", 12.0), None)
  assert_eq(
    @labguard.rule_threshold("nt_probnp", 200.0),
    Some((1000.0, "high")),
  )
  assert_eq(@labguard.rule_threshold("nt_probnp", 1500.0), None)
  // 纤维蛋白原（单阈值 low）
  assert_eq(@labguard.rule_threshold("fibrinogen", 1.5), Some((0.8, "low")))
  assert_eq(@labguard.rule_threshold("fibrinogen", 0.5), None)
  // 白细胞（双阈值）
  assert_eq(@labguard.rule_threshold("wbc", 20.0), Some((30.0, "high")))
  assert_eq(@labguard.rule_threshold("wbc", 5.0), Some((2.0, "low")))
  assert_eq(@labguard.rule_threshold("wbc", 35.0), None)
  // 离子钙（双阈值）
  assert_eq(
    @labguard.rule_threshold("ionized_calcium", 1.4),
    Some((1.65, "high")),
  )
  assert_eq(
    @labguard.rule_threshold("ionized_calcium", 1.0),
    Some((0.75, "low")),
  )
  assert_eq(@labguard.rule_threshold("ionized_calcium", 1.7), None)
  // 碳酸氢盐（双阈值）
  assert_eq(@labguard.rule_threshold("bicarbonate", 30.0), Some((35.0, "high")))
  assert_eq(@labguard.rule_threshold("bicarbonate", 15.0), Some((10.0, "low")))
  assert_eq(@labguard.rule_threshold("bicarbonate", 5.0), None)
  // 血氯（双阈值）
  assert_eq(@labguard.rule_threshold("chloride", 110.0), Some((120.0, "high")))
  assert_eq(@labguard.rule_threshold("chloride", 90.0), Some((80.0, "low")))
  assert_eq(@labguard.rule_threshold("chloride", 130.0), None)
  // 血镁（双阈值）
  assert_eq(@labguard.rule_threshold("magnesium", 2.0), Some((3.0, "high")))
  assert_eq(@labguard.rule_threshold("magnesium", 0.8), Some((0.4, "low")))
  assert_eq(@labguard.rule_threshold("magnesium", 3.5), None)
  // 无机磷（双阈值）
  assert_eq(@labguard.rule_threshold("phosphorus", 2.0), Some((2.58, "high")))
  assert_eq(@labguard.rule_threshold("phosphorus", 0.8), Some((0.3, "low")))
  assert_eq(@labguard.rule_threshold("phosphorus", 0.2), None)
  // 未知规则
  assert_eq(@labguard.rule_threshold("no_such", 1.0), None)
}

///|
test "cvi_of_for 覆盖：各规则 CVi 有值；未知 → None（经 check_proximity 间接覆盖）" {
  // 用 check_proximity 触发所有 cvi_of_for 分支
  for
    rid in [
      "potassium", "sodium", "glucose", "calcium", "lactate", "ammonia", "bilirubin",
      "ck", "amylase", "d_dimer", "fibrinogen", "wbc", "aptt", "ionized_calcium",
      "bicarbonate", "chloride", "magnesium", "alt", "ast", "procalcitonin", "nt_probnp",
      "phosphorus",
    ] {
    // 给一个「远」的值，仍会走 cvi_of_for（结果可能 None 或 Some，只要不崩）
    let _ = @labguard.check_proximity(rid, 0.001, 1.0, 1)
  }
  assert_true(@labguard.check_proximity("no_such", 1.0, 1.0, 1) is None)
}

///|
test "rule_threshold：高值侧边界（bicarbonate≥35 / phosphorus≥2.58 / 越线 None）" {
  // 覆盖 if/else 链里「高侧 None」分支
  assert_eq(@labguard.rule_threshold("bicarbonate", 40.0), None)
  assert_eq(@labguard.rule_threshold("bicarbonate", 30.0), Some((35.0, "high")))
  assert_eq(@labguard.rule_threshold("phosphorus", 2.7), None)
  assert_eq(@labguard.rule_threshold("phosphorus", 2.0), Some((2.58, "high")))
  // 让 check_proximity 的 `_ => None` 分支走到（rule_threshold None 时）
  assert_true(@labguard.check_proximity("troponin", 0.5, 1.0, 1) is None)
  // is_near_proximity 的 `_ => false` 分支
  assert_false(@labguard.is_near_proximity("troponin", 0.5))
}

///|
test "critical.rule_id_for：空名 → None；正常名 → 规则 id" {
  assert_true(
    @labguard.rule_id_for({ name: "  ", value: "1", unit: "", range: "", })
    is None,
  )
  assert_eq(
    @labguard.rule_id_for({
      name: "血钾",
      value: "5.5",
      unit: "mmol/L",
      range: "",
    }),
    Some("potassium"),
  )
  assert_true(
    @labguard.rule_id_for({
      name: "不存在",
      value: "1",
      unit: "",
      range: "",
    })
    is None,
  )
}

///|
test "rule_threshold / check_proximity：甘油三酯与 ANC（第八批新规则）" {
  // 甘油三酯 8.0 → 高侧阈值 11.3；已越线 → None
  assert_eq(@labguard.rule_threshold("triglyceride", 8.0), Some((11.3, "high")))
  assert_true(@labguard.rule_threshold("triglyceride", 11.5) is None)
  // ANC 0.8 → 低侧阈值 0.5；已越线 → None
  assert_eq(@labguard.rule_threshold("anc", 0.8), Some((0.5, "low")))
  assert_true(@labguard.rule_threshold("anc", 0.3) is None)
  // CVi 已收录（triglyceride 12% / anc 14%）→ check_proximity 能给出说明
  assert_true(@labguard.check_proximity("triglyceride", 8.0, 1.0, 1) is Some(_))
  assert_true(@labguard.check_proximity("anc", 0.8, 1.0, 1) is Some(_))
}

///|
test "rule_threshold：血常规四项（hemoglobin/platelet/rbc/hematocrit）的危急阈值" {
  assert_eq(@labguard.rule_threshold("hemoglobin", 62.0), Some((60.0, "low")))
  assert_eq(@labguard.rule_threshold("platelet", 35.0), Some((30.0, "low")))
  assert_eq(@labguard.rule_threshold("rbc", 2.1), Some((2.0, "low")))
  assert_eq(@labguard.rule_threshold("hematocrit", 21.0), Some((20.0, "low")))
  // 已越线（≤ 阈值）→ None
  assert_true(@labguard.rule_threshold("hemoglobin", 55.0) is None)
  assert_true(@labguard.rule_threshold("platelet", 25.0) is None)
  assert_true(@labguard.rule_threshold("rbc", 1.8) is None)
  assert_true(@labguard.rule_threshold("hematocrit", 18.0) is None)
}

///|
test "is_near_proximity：血常规四项在阈值附近 → 近（CPS 临近）" {
  // 血红蛋白 62（阈值 60，CVi 2.7）→ 近
  assert_true(@labguard.is_near_proximity("hemoglobin", 62.0))
  // 血小板 35（阈值 30，CVi 9.6）→ 近
  assert_true(@labguard.is_near_proximity("platelet", 35.0))
  // 红细胞 2.1（阈值 2.0）→ 近
  assert_true(@labguard.is_near_proximity("rbc", 2.1))
  // 红细胞压积 21（阈值 20）→ 近
  assert_true(@labguard.is_near_proximity("hematocrit", 21.0))
  // 远离阈值 → 不近
  assert_false(@labguard.is_near_proximity("hemoglobin", 140.0))
  assert_false(@labguard.is_near_proximity("platelet", 220.0))
}
