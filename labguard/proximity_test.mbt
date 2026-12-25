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
}

///|
test "proximity_steps：血钾 5.5 → 阈值 6.0，RD ≈ 1.854" {
  match @labguard.proximity_steps(5.5, 6.0, 1.0, 4.8) {
    Some(rd) => assert_true(rd > 1.84 && rd < 1.87)
    None => fail("应返回 Some")
  }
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
test "crossing_probability：血钾 5.5 → 6.0，k=1/2/4 概率 ≈ 6.37%/18.98%/35.39%" {
  match @labguard.crossing_probability(5.5, 6.0, 1.0, 4.8, 1) {
    Some(p) => assert_true(p > 0.06 && p < 0.067)
    None => fail("应返回 Some")
  }
  match @labguard.crossing_probability(5.5, 6.0, 1.0, 4.8, 2) {
    Some(p) => assert_true(p > 0.185 && p < 0.195)
    None => fail("应返回 Some")
  }
  match @labguard.crossing_probability(5.5, 6.0, 1.0, 4.8, 4) {
    Some(p) => assert_true(p > 0.348 && p < 0.36)
    None => fail("应返回 Some")
  }
}

///|
test "crossing_probability：k<=0 → None；k 越大越接近 1" {
  assert_true(@labguard.crossing_probability(5.5, 6.0, 1.0, 4.8, 0) is None)
  let a = @labguard.crossing_probability(5.5, 6.0, 1.0, 4.8, 1)
  let b = @labguard.crossing_probability(5.5, 6.0, 1.0, 4.8, 100)
  match (a, b) {
    (Some(x), Some(y)) => assert_true(y > x && y > 0.8)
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
test "proximity_assess：血钾 5.5 → 6.0（k=1）→ grade B、越线概率约 6.4%" {
  match @labguard.proximity_assess(5.5, 6.0, 1.0, 4.8, 1) {
    Some(r) => {
      assert_true(r.grade.has_prefix("B"))
      assert_true(r.p_cross > 0.06 && r.p_cross < 0.067)
      assert_true(r.note.contains("RCV 步距"))
    }
    None => fail("应返回 Some")
  }
  // 非法输入
  assert_true(@labguard.proximity_assess(0.0, 6.0, 1.0, 4.8, 1) is None)
}
