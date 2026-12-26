// Sigma 度量测试。

///|
test "sigma_metric：TEa=7.5, bias=2.0, CV=1.5 → Σ=3.67「临界」" {
  match @labguard.sigma_metric(7.5, 2.0, 1.5) {
    Some(r) => {
      assert_true(r.sigma > 3.6 && r.sigma < 3.7)
      assert_eq(r.level, "临界")
      assert_true(r.note.contains("Σ"))
    }
    None => fail("应返回 Some")
  }
}

///|
test "sigma_metric：各档位（≥6 世界级 / ≥5 优秀 / ≥4 良好 / <3 差）" {
  // TEa=10, bias=0, CV=1 → Σ=10 → 世界级
  match @labguard.sigma_metric(10.0, 0.0, 1.0) {
    Some(r) => assert_eq(r.level, "世界级")
    None => fail("应返回 Some")
  }
  // TEa=6, bias=0, CV=1 → 6 → 世界级
  match @labguard.sigma_metric(6.0, 0.0, 1.0) {
    Some(r) => assert_eq(r.level, "世界级")
    None => fail("应返回 Some")
  }
  // TEa=5.5, bias=0, CV=1 → 5.5 → 优秀
  match @labguard.sigma_metric(5.5, 0.0, 1.0) {
    Some(r) => assert_eq(r.level, "优秀")
    None => fail("应返回 Some")
  }
  // TEa=4.5 → 良好
  match @labguard.sigma_metric(4.5, 0.0, 1.0) {
    Some(r) => assert_eq(r.level, "良好")
    None => fail("应返回 Some")
  }
  // TEa=2, bias=0, CV=1 → 差
  match @labguard.sigma_metric(2.0, 0.0, 1.0) {
    Some(r) => assert_eq(r.level, "差")
    None => fail("应返回 Some")
  }
  // 负 bias → 取绝对值
  match @labguard.sigma_metric(10.0, -2.0, 1.0) {
    Some(r) => assert_true(r.sigma > 7.9 && r.sigma < 8.1)
    None => fail("应返回 Some")
  }
  // 非法
  assert_true(@labguard.sigma_metric(0.0, 0.0, 1.0) is None)
  assert_true(@labguard.sigma_metric(7.0, 0.0, 0.0) is None)
}

///|
test "sigma_qc_rule：各 Sigma 水平的质控规则" {
  assert_true(@labguard.sigma_qc_rule(6.5).contains("1_3s"))
  assert_true(@labguard.sigma_qc_rule(5.5).contains("2_2s"))
  assert_true(@labguard.sigma_qc_rule(4.5).contains("多规则"))
  assert_true(@labguard.sigma_qc_rule(3.5).contains("更严"))
  assert_true(@labguard.sigma_qc_rule(2.5).contains("不可接受"))
}
