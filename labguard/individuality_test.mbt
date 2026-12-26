// 个体性指数（Index of Individuality）测试。

///|
test "index_of_individuality：钾（CVi 4.8, CVtot 12.7）→ II≈0.408「低」" {
  match @labguard.index_of_individuality(4.8, 12.7) {
    Some(r) => {
      assert_true(r.ii > 0.40 && r.ii < 0.42)
      assert_true(r.cvge > 11.5 && r.cvge < 12.0)
      assert_eq(r.level, "低")
      assert_true(r.note.contains("个体监测有用"))
    }
    None => fail("应返回 Some")
  }
}

///|
test "index_of_individuality：CVi 10, CVtot 12 → II≈1.51「高」（需个体化）" {
  match @labguard.index_of_individuality(10.0, 12.0) {
    Some(r) => {
      assert_true(r.ii > 1.5 && r.ii < 1.52)
      assert_eq(r.level, "高")
      assert_true(r.note.contains("个体化"))
    }
    None => fail("应返回 Some")
  }
}

///|
test "index_of_individuality：中间（II≈1）与非法" {
  // CVi=7, CVtot=9.9 → CVg=√(98.01−49)=7.0 → II=1.0（中）
  match @labguard.index_of_individuality(7.0, 9.9) {
    Some(r) => {
      assert_true(r.level == "中")
      assert_true(r.ii > 0.95 && r.ii < 1.05)
    }
    None => fail("应返回 Some")
  }
  assert_true(@labguard.index_of_individuality(0.0, 10.0) is None)
  assert_true(@labguard.index_of_individuality(-1.0, 10.0) is None)
  assert_true(@labguard.index_of_individuality(10.0, 5.0) is None) // CVtot<CVi
  assert_true(@labguard.index_of_individuality(10.0, 10.0) is None) // 相等 → CVg=0
}

///|
test "cvge_from_sd：mean=4.0 sd=0.5 CVi=4.8 → CVtot=12.5 → CVg≈11.54" {
  match @labguard.cvge_from_sd(4.0, 0.5, 4.8) {
    Some(v) => assert_true(v > 11.5 && v < 11.6)
    None => fail("应返回 Some")
  }
  assert_true(@labguard.cvge_from_sd(0.0, 1.0, 4.8) is None)
  assert_true(@labguard.cvge_from_sd(4.0, -1.0, 4.8) is None)
  assert_true(@labguard.cvge_from_sd(4.0, 0.1, 10.0) is None) // CVi > CVtot
  assert_true(@labguard.cvge_from_sd(4.0, 0.2, 5.0) is None) // CVtot=5, CVi=5 → 0
}
