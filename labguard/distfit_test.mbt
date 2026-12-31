// 分布拟合（DistributionFit）测试：期望值用 Python 独立复算。

///|
test "distribution_fit：近正态样本 + 中心矩定义 → parametric" {
  let xs : Array[Double] = [
    4.55, 3.76, 4.08, 3.98, 4.14, 3.68, 3.82, 4.16, 3.89, 3.76, 4.17, 3.92, 3.6,
    3.51, 3.82, 3.77, 4.04, 3.44, 4.23, 4.38,
  ]
  // Python 中心矩独立复算：mean=3.935, sd=0.2870, g1=0.2583, g2=-0.4676, JB=0.4046
  match @labguard.distribution_fit(xs) {
    Some(r) => {
      assert_true(r.mean > 3.92 && r.mean < 3.95)
      assert_true(r.sd > 0.28 && r.sd < 0.30)
      assert_true(r.skew > 0.24 && r.skew < 0.28)
      assert_true(r.kurt > -0.55 && r.kurt < -0.38)
      assert_true(r.jb > 0.32 && r.jb < 0.49)
      assert_true(r.normal_ok)
      assert_eq(r.rec_method, "parametric")
    }
    None => fail("应返回 Some")
  }
  // [1..8]：g1=0，g2=-26/21=-1.2381，JB=0.5110（不能用 n−1 的 SD 算中心矩）。
  match @labguard.distribution_fit([1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0]) {
    Some(r) => {
      assert_true(r.skew.abs() < 0.000001)
      assert_true(r.kurt > -1.239 && r.kurt < -1.237)
      assert_true(r.jb > 0.510 && r.jb < 0.512)
    }
    None => fail("均匀样本应返回 Some")
  }
}

///|
test "distribution_fit：正偏样本 → lognormal（ln 后通过正态）" {
  let ys : Array[Double] = [
    1.0, 1.2, 1.5, 1.8, 2.0, 2.5, 3.0, 4.0, 6.0, 10.0, 1.1, 1.3, 1.6, 2.2, 3.3, 4.5,
    7.0, 12.0, 1.0, 1.4,
  ]
  // Python: mean=3.42, sd=3.1005, g1=1.6098, g2=1.6168, JB=10.8169; log JB=1.7479
  match @labguard.distribution_fit(ys) {
    Some(r) => {
      assert_true(r.skew > 1.55 && r.skew < 1.67)
      assert_true(r.jb > 10.5 && r.jb < 11.1)
      assert_true(r.jb_log > 1.6 && r.jb_log < 1.9)
      assert_false(r.normal_ok)
      assert_true(r.lognormal_ok)
      assert_eq(r.rec_method, "lognormal")
    }
    None => fail("应返回 Some")
  }
}

///|
test "distribution_fit：含非正数 → 不做对数正态 → nonparametric" {
  let zs : Array[Double] = [
    -5.0, -3.0, -1.0, 0.0, 1.0, 2.0, 3.0, 5.0, 8.0, 15.0, 25.0, 50.0,
  ]
  match @labguard.distribution_fit(zs) {
    Some(r) => {
      assert_eq(r.jb_log, -1.0)
      assert_false(r.lognormal_ok)
      assert_eq(r.rec_method, "nonparametric")
    }
    None => fail("应返回 Some")
  }
}

///|
test "distribution_fit：样本不足 / 非有限派生统计量 → None" {
  assert_true(@labguard.distribution_fit([1.0, 2.0, 3.0]) is None)
  assert_true(
    @labguard.distribution_fit([1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]) is None,
  )
  // 均值与样本 SD 有限，但 m4 与 m2² 溢出 → None，不能返回 NaN。
  assert_true(
    @labguard.distribution_fit([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0e80])
    is None,
  )
}

///|
test "distribution_fit：ln 后 SD=0（全为 1.0 的取值 → 但原 SD 也 0 已返回 None）" {
  // 原样本 sd>0 但 log 后 sd=0 不可能（x>0 且 sd>0 → log sd>0）；构造 x = 常数+微小扰动
  let xs : Array[Double] = [
    1.0001, 1.0002, 1.0003, 1.0004, 1.0005, 1.0006, 1.0007, 1.0008, 1.0009, 1.001,
  ]
  // log 后 SD 极小但不为 0；只要不崩
  assert_true(@labguard.distribution_fit(xs) is Some(_))
}
