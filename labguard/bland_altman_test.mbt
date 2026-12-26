// Bland-Altman 测试。

///|
test "bland_altman：a=[1..5], b=[1.1,2.1,2.9,4.2,4.8] → bias=-0.02, LoA≈[-0.34,0.30]" {
  let a : Array[Double] = [1.0, 2.0, 3.0, 4.0, 5.0]
  let b : Array[Double] = [1.1, 2.1, 2.9, 4.2, 4.8]
  match @labguard.bland_altman(a, b) {
    Some(r) => {
      assert_eq(r.n, 5)
      assert_true(r.bias > -0.03 && r.bias < -0.01)
      assert_true(r.sd_diff > 0.15 && r.sd_diff < 0.18)
      assert_true(r.loa_low > -0.36 && r.loa_low < -0.32)
      assert_true(r.loa_high > 0.29 && r.loa_high < 0.31)
      assert_true(r.within_loa_pct > 99.0)
    }
    None => fail("应返回 Some")
  }
  // 非法
  assert_true(@labguard.bland_altman([1.0], [1.0]) is None)
  assert_true(@labguard.bland_altman([1.0, 2.0], [1.0]) is None)
}

///|
test "icc_approx：高度一致的 a/b → ICC≈0.99；不一致 → ICC 变低" {
  let a : Array[Double] = [1.0, 2.0, 3.0, 4.0, 5.0]
  let b : Array[Double] = [1.1, 2.1, 2.9, 4.2, 4.8]
  match @labguard.icc_approx(a, b) {
    Some(v) => assert_true(v > 0.95)
    None => fail("应返回 Some")
  }
  // 完全一致 → ICC=1
  match @labguard.icc_approx(a, a) {
    Some(v) => assert_true(v > 0.999)
    None => fail("应返回 Some")
  }
  // 不一致：b 是 a 的 2 倍 → 差异大
  let b2 : Array[Double] = [2.0, 4.0, 6.0, 8.0, 10.0]
  match @labguard.icc_approx(a, b2) {
    Some(v) => assert_true(v < 0.9)
    None => fail("应返回 Some")
  }
  // 非法：n<2 / 长度不等 / 均值方差 0（常数组）
  assert_true(@labguard.icc_approx([1.0], [1.0]) is None)
  assert_true(@labguard.icc_approx([1.0, 2.0], [1.0]) is None)
  assert_true(@labguard.icc_approx([1.0, 1.0], [1.0, 1.0]) is None)
}
