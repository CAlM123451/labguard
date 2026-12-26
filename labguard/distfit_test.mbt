// 分布拟合（DistributionFit）测试：期望值用 Python 独立复算。

///|
test "distribution_fit：近正态样本 → parametric" {
  let xs : Array[Double] = [
    4.55, 3.76, 4.08, 3.98, 4.14, 3.68, 3.82, 4.16, 3.89, 3.76, 4.17, 3.92, 3.6,
    3.51, 3.82, 3.77, 4.04, 3.44, 4.23, 4.38,
  ]
  // Python: mean=3.935, sd=0.287, g1=0.2392, g2=-0.7145, JB=0.6161
  match @labguard.distribution_fit(xs) {
    Some(r) => {
      assert_true(r.mean > 3.92 && r.mean < 3.95)
      assert_true(r.sd > 0.28 && r.sd < 0.30)
      assert_true(r.skew > 0.2 && r.skew < 0.3)
      assert_true(r.kurt > -0.8 && r.kurt < -0.6)
      assert_true(r.jb > 0.5 && r.jb < 0.75)
      assert_true(r.normal_ok)
      assert_eq(r.rec_method, "parametric")
    }
    None => fail("应返回 Some")
  }
}

///|
test "distribution_fit：正偏样本 → lognormal（ln 后通过正态）" {
  let ys : Array[Double] = [
    1.0, 1.2, 1.5, 1.8, 2.0, 2.5, 3.0, 4.0, 6.0, 10.0, 1.1, 1.3, 1.6, 2.2, 3.3, 4.5,
    7.0, 12.0, 1.0, 1.4,
  ]
  // Python: mean=3.42, sd=3.1005, g1=1.4906, g2=1.1666, JB=8.5407; log JB=1.8779
  match @labguard.distribution_fit(ys) {
    Some(r) => {
      assert_true(r.skew > 1.4 && r.skew < 1.6)
      assert_true(r.jb > 8.3 && r.jb < 8.8)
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
test "distribution_fit：样本 <8 / 常数 → None" {
  assert_true(@labguard.distribution_fit([1.0, 2.0, 3.0]) is None)
  assert_true(
    @labguard.distribution_fit([1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]) is None,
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
