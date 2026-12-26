// 阈值评价测试（Youden + DCA）。

///|
test "youden_scan：cases=[7.5,8,9,10] controls=[4,5,6,6.5] → t=7.0 时 J=1.0 最大" {
  let cases : Array[Double] = [7.5, 8.0, 9.0, 10.0]
  let controls : Array[Double] = [4.0, 5.0, 6.0, 6.5]
  match @labguard.youden_scan(cases, controls, [5.0, 6.0, 7.0, 8.0]) {
    Some(pts) => {
      assert_eq(pts.length(), 4)
      // t=7.0: sens 100% spec 100% J=1.0
      assert_true(pts[2].youden > 0.99)
      assert_true(pts[0].youden > 0.24 && pts[0].youden < 0.26) // t=5
      // best = t=7.0
      match @labguard.best_youden(pts) {
        Some(b) => assert_eq(b.threshold, 7.0)
        None => fail("best 应返回 Some")
      }
    }
    None => fail("应返回 Some")
  }
}

///|
test "youden_scan：空输入 → None；best_youden 空 → None" {
  assert_true(@labguard.youden_scan([], [1.0], [1.0]) is None)
  assert_true(@labguard.youden_scan([1.0], [], [1.0]) is None)
  assert_true(@labguard.youden_scan([1.0], [1.0], []) is None)
  assert_true(@labguard.best_youden([]) is None)
}

///|
test "net_benefit：t=7.0, pt=0.2 → 0.5；NB_all=0.375" {
  let cases : Array[Double] = [7.5, 8.0, 9.0, 10.0]
  let controls : Array[Double] = [4.0, 5.0, 6.0, 6.5]
  match @labguard.net_benefit(cases, controls, 7.0, 0.2) {
    Some(v) => assert_true(v > 0.49 && v < 0.51)
    None => fail("应返回 Some")
  }
  match @labguard.net_benefit_all(4, 4, 0.2) {
    Some(v) => assert_true(v > 0.37 && v < 0.38)
    None => fail("应返回 Some")
  }
  // 非法
  assert_true(@labguard.net_benefit(cases, controls, 7.0, 0.0) is None)
  assert_true(@labguard.net_benefit(cases, controls, 7.0, 1.0) is None)
  assert_true(@labguard.net_benefit([], [], 7.0, 0.2) is None)
  assert_true(@labguard.net_benefit_all(0, 0, 0.2) is None)
  assert_true(@labguard.net_benefit_all(4, 4, 1.0) is None)
}

///|
test "net_benefit 覆盖：有 control ≥ 阈值（fp>0）" {
  let cases : Array[Double] = [7.5, 8.0, 9.0, 10.0]
  let controls : Array[Double] = [4.0, 7.2, 6.0, 6.5] // 7.2 ≥ 7.0 → fp=1
  match @labguard.net_benefit(cases, controls, 7.0, 0.2) {
    Some(v) =>
      // n=8: tp=4, fp=1 → 4/8 - 1/8·0.25 = 0.5 - 0.03125 = 0.46875
      assert_true(v > 0.46 && v < 0.48)
    None => fail("应返回 Some")
  }
}
