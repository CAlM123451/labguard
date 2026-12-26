// Harrell-Davis 分位数测试（期望值用 scipy beta 复算）。

///|
test "hd_quantile：[1..5] 中位=3.0；p=0.025≈1.0308；p=0.975≈4.9692" {
  let xs : Array[Double] = [1.0, 2.0, 3.0, 4.0, 5.0]
  match @labguard.hd_quantile(xs, 0.5) {
    Some(v) => assert_true(v > 2.99 && v < 3.01)
    None => fail("应返回 Some")
  }
  match @labguard.hd_quantile(xs, 0.025) {
    Some(v) => assert_true(v > 1.02 && v < 1.04)
    None => fail("应返回 Some")
  }
  match @labguard.hd_quantile(xs, 0.975) {
    Some(v) => assert_true(v > 4.96 && v < 4.98)
    None => fail("应返回 Some")
  }
}

///|
test "hd_quantile：[10..100] 中位=55；p=0.025≈10.83；p=0.975≈99.17" {
  let xs : Array[Double] = [
    10.0, 20.0, 30.0, 40.0, 50.0, 60.0, 70.0, 80.0, 90.0, 100.0,
  ]
  match @labguard.hd_quantile(xs, 0.5) {
    Some(v) => assert_true(v > 54.9 && v < 55.1)
    None => fail("应返回 Some")
  }
  match @labguard.hd_quantile(xs, 0.025) {
    Some(v) => assert_true(v > 10.7 && v < 11.0)
    None => fail("应返回 Some")
  }
  match @labguard.hd_quantile(xs, 0.975) {
    Some(v) => assert_true(v > 99.0 && v < 99.3)
    None => fail("应返回 Some")
  }
}

///|
test "hd_quantile：非法（n<2 / p 越界）→ None" {
  assert_true(@labguard.hd_quantile([1.0], 0.5) is None)
  assert_true(@labguard.hd_quantile([1.0, 2.0], 0.0) is None)
  assert_true(@labguard.hd_quantile([1.0, 2.0], 1.0) is None)
}

///|
test "order_quantile：直接取次序统计量（对照）" {
  let xs : Array[Double] = [1.0, 2.0, 3.0, 4.0, 5.0]
  assert_eq(@labguard.order_quantile(xs, 0.5), Some(3.0))
  match @labguard.order_quantile(xs, 0.025) {
    Some(v) => assert_true(v == 1.0)
    None => fail("应返回 Some")
  }
  assert_true(@labguard.order_quantile([], 0.5) is None)
  assert_true(@labguard.order_quantile(xs, 0.0) is None)
}

///|
test "order_quantile 钳位：p=0.999（idx>=n → n-1）；p 很小（idx=0）" {
  let xs : Array[Double] = [1.0, 2.0, 3.0, 4.0, 5.0]
  match @labguard.order_quantile(xs, 0.999) {
    Some(v) => assert_eq(v, 5.0)
    None => fail("应返回 Some")
  }
  match @labguard.order_quantile(xs, 0.001) {
    Some(v) => assert_eq(v, 1.0)
    None => fail("应返回 Some")
  }
}
