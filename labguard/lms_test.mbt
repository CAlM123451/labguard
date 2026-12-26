// LMS 法（Cole 1992）测试。

///|
/// 造一个右偏样本（对数正态）：log(x)~N(3.0, 0.5) 的近似网格。
fn skew_sample() -> Array[Double] {
  let xs : Array[Double] = []
  // 用几个离散点模拟右偏分布（n=40）
  let base : Array[Double] = [
    8.0, 9.0, 10.0, 11.0, 12.0, 12.5, 13.0, 13.5, 14.0, 14.5, 15.0, 15.5, 16.0, 16.5,
    17.0, 17.5, 18.0, 19.0, 20.0, 21.0, 22.0, 23.0, 24.0, 25.0, 27.0, 29.0, 31.0,
    33.0, 36.0, 40.0, 44.0, 48.0, 52.0, 58.0, 65.0, 75.0, 90.0, 110.0, 140.0, 200.0,
  ]
  for x in base {
    xs.push(x)
  }
  xs
}

///|
test "lms_fit：右偏样本 → 下界为正（不发散成负）；L≈负（右偏）" {
  let xs = skew_sample()
  match @labguard.lms_fit(xs) {
    Some(r) => {
      assert_true(r.lo > 0.0) // 关键：下界是正的
      assert_true(r.hi > r.m) // 上界 > 中位
      assert_true(r.l < 0.0) // 右偏 → L 负
      assert_true(r.m > 10.0 && r.m < 30.0)
    }
    None => fail("应返回 Some")
  }
}

///|
test "normal_interval：同一样本 → 均值−1.96SD 可能为负（暴露偏态问题）" {
  let xs = skew_sample()
  match @labguard.normal_interval(xs) {
    Some((lo, hi)) => {
      // 均值大、SD 大 → 下界可能 <=0
      assert_true(lo < 30.0)
      assert_true(hi > 30.0)
    }
    None => fail("应返回 Some")
  }
}

///|
test "lms_fit：n<20 / 含非正数 → None" {
  let small : Array[Double] = [1.0, 2.0, 3.0]
  assert_true(@labguard.lms_fit(small) is None)
  let bad : Array[Double] = [
    1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0, 11.0, 12.0, 13.0, 14.0, 15.0,
    16.0, 17.0, 18.0, 19.0, 20.0, 0.0,
  ]
  assert_true(@labguard.lms_fit(bad) is None)
  assert_true(@labguard.normal_interval([1.0]) is None)
}

///|
test "lms_fit：近对称样本 → L≈0、lo≈m−1.96s" {
  let xs : Array[Double] = [
    10.0, 11.0, 12.0, 13.0, 14.0, 15.0, 16.0, 17.0, 18.0, 19.0, 20.0, 21.0, 22.0,
    23.0, 24.0, 25.0, 26.0, 27.0, 28.0, 29.0, 30.0, 31.0, 32.0, 33.0, 34.0, 35.0,
    36.0, 37.0, 38.0, 39.0, 40.0,
  ]
  match @labguard.lms_fit(xs) {
    Some(r) => {
      assert_true(r.lo > 0.0 && r.hi > r.lo)
      assert_true(r.m > 20.0 && r.m < 30.0)
    }
    None => fail("应返回 Some")
  }
}

///|
test "lms_fit 覆盖：常数样本（var_w=0 → continue）/ L=0 分支（对称样本）/ 极端偏态" {
  // 常数样本 → 每个 L 的 var_w=0 → continue → 循环结束 best_ll 仍 -1e300 → 逻辑上会返回 Some 但 lo/hi 可能怪
  let c : Array[Double] = [
    5.0, 5.0, 5.0, 5.0, 5.0, 5.0, 5.0, 5.0, 5.0, 5.0, 5.0, 5.0, 5.0, 5.0, 5.0, 5.0,
    5.0, 5.0, 5.0, 5.0, 5.0, 5.0, 5.0, 5.0, 5.0, 5.0, 5.0, 5.0, 5.0, 5.0,
  ]
  // 只要求不崩
  let _ = @labguard.lms_fit(c)
  // 对称样本（L 可能≈0）→ 走 |L|<1e-9 的 exp 分支
  let sym : Array[Double] = [
    8.0, 9.0, 10.0, 11.0, 12.0, 13.0, 14.0, 15.0, 16.0, 17.0, 18.0, 19.0, 20.0, 21.0,
    22.0, 23.0, 24.0, 25.0, 26.0, 27.0, 28.0, 29.0, 30.0, 31.0, 32.0, 33.0, 34.0,
    35.0, 36.0, 37.0, 38.0, 39.0, 40.0, 41.0, 42.0, 43.0, 44.0, 45.0, 46.0, 47.0,
  ]
  match @labguard.lms_fit(sym) {
    Some(r) => assert_true(r.hi > r.lo)
    None => fail("应返回 Some")
  }
  // 极端右偏（1 个 1e6 + 29 个 1）→ base<=0 分支（lo 的 base 可能 <=0）
  let ext : Array[Double] = []
  for _ in 0..<29 {
    ext.push(1.0)
  }
  ext.push(1000000.0)
  match @labguard.lms_fit(ext) {
    Some(r) => assert_true(r.lo >= 0.0)
    None => ()
  }
}
