// 参考限置信区间（二项秩法）测试。期望值用 Python 精确二项算。

///|
fn sorted_1_to_n(n : Int32) -> Array[Double] {
  let xs : Array[Double] = []
  for i in 1..<=n {
    xs.push(i.to_double())
  }
  xs
}

///|
test "ref_limit_ci：n=120, p=0.025, 95% → 秩区间 [1,7]" {
  let xs = sorted_1_to_n(120)
  match @labguard.ref_limit_ci(xs, 0.025, 0.05) {
    Some(ci) => {
      assert_eq(ci.r_low, 1)
      assert_eq(ci.r_high, 7)
      assert_true(ci.max_prob > 0.95)
      assert_eq(ci.low_val, 1.0)
      assert_eq(ci.high_val, 7.0)
    }
    None => fail("应返回 Some")
  }
}

///|
test "ref_limit_ci：n=400, p=0.025, 95% → 秩区间 [6,18]" {
  let xs = sorted_1_to_n(400)
  match @labguard.ref_limit_ci(xs, 0.025, 0.05) {
    Some(ci) => {
      assert_eq(ci.r_low, 6)
      assert_eq(ci.r_high, 18)
    }
    None => fail("应返回 Some")
  }
}

///|
test "ref_limit_ci：n=20, p=0.025 → None（样本太小，95% 秩区间不存在）" {
  let xs = sorted_1_to_n(20)
  assert_true(@labguard.ref_limit_ci(xs, 0.025, 0.05) is None)
}

///|
test "ref_limit_ci：非法参数 → None（n<10 / p 越界 / alpha 越界）" {
  let xs = sorted_1_to_n(50)
  assert_true(@labguard.ref_limit_ci(xs, 0.0, 0.05) is None)
  assert_true(@labguard.ref_limit_ci(xs, 0.5, 0.0) is None)
  assert_true(@labguard.ref_limit_ci(xs, 0.5, 1.0) is None)
  assert_true(@labguard.ref_limit_ci(sorted_1_to_n(5), 0.025, 0.05) is None)
}

///|
test "ref_limit_ci：p=0.975 上侧 → 秩区间在高端" {
  let xs = sorted_1_to_n(200)
  match @labguard.ref_limit_ci(xs, 0.975, 0.05) {
    Some(ci) => {
      assert_true(ci.r_low > 150)
      assert_true(ci.r_high <= 200)
      assert_true(ci.low_val >= 150.0)
    }
    None => fail("应返回 Some")
  }
}

///|
test "ref_limit_ci：小 n + p=0.975 → r_high 钳到 n（不越界）" {
  let xs = sorted_1_to_n(29)
  match @labguard.ref_limit_ci(xs, 0.975, 0.05) {
    Some(ci) => {
      assert_true(ci.r_high <= 29)
      assert_true(ci.high_val <= 29.0)
      assert_true(ci.low_val >= 1.0)
    }
    None => () // 也可能样本不足
  }
  // n=60 的 p=0.975
  match @labguard.ref_limit_ci(sorted_1_to_n(60), 0.975, 0.05) {
    Some(ci) => assert_true(ci.r_high <= 60)
    None => ()
  }
}
