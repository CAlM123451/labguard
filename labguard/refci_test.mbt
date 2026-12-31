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
test "ref_limit_ci：n=120, p=0.025, 95% → 秩区间 [1,10]（真实覆盖事件）" {
  let xs = sorted_1_to_n(120)
  match @labguard.ref_limit_ci(xs, 0.025, 0.05) {
    Some(ci) => {
      assert_eq(ci.r_low, 1)
      assert_eq(ci.r_high, 10)
      assert_true(ci.max_prob > 0.951 && ci.max_prob < 0.952)
      assert_eq(ci.low_val, 1.0)
      assert_eq(ci.high_val, 10.0)
    }
    None => fail("应返回 Some")
  }
}

///|
test "ref_limit_ci：n=400, p=0.025, 95% → 秩区间 [5,18]" {
  let xs = sorted_1_to_n(400)
  match @labguard.ref_limit_ci(xs, 0.025, 0.05) {
    Some(ci) => {
      assert_eq(ci.r_low, 5)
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
  assert_true(@labguard.ref_limit_ci(xs, 0.0 / 0.0, 0.05) is None)
  assert_true(@labguard.ref_limit_ci(xs, 0.5, 0.0 / 0.0) is None)
  // n=10、p=0.5：[2,9] 对应 P(2≤K≤8)=957/1024≈97.85%。
  match @labguard.ref_limit_ci(sorted_1_to_n(10), 0.5, 0.05) {
    Some(ci) => {
      assert_eq(ci.r_low, 2)
      assert_eq(ci.r_high, 9)
      assert_true(ci.max_prob > 0.978 && ci.max_prob < 0.979)
    }
    None => fail("n=10、p=0.5 应有秩区间")
  }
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
test "ref_limit_ci：小 n + p=0.975 → 无法达到目标覆盖时返回 None" {
  let xs = sorted_1_to_n(29)
  assert_true(@labguard.ref_limit_ci(xs, 0.975, 0.05) is None)
  assert_true(@labguard.ref_limit_ci(sorted_1_to_n(60), 0.975, 0.05) is None)
}
