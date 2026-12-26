// 不确定度感知 RCV 测试。

///|
test "rcv_uncertainty：CVi=4.8 CVa=1.0 u=0 → 13.59（= 经典 RCV）" {
  match @labguard.rcv_uncertainty(4.8, 1.0, 0.0, 1.96) {
    Some(v) => assert_true(v > 13.5 && v < 13.7)
    None => fail("应返回 Some")
  }
}

///|
test "rcv_uncertainty：加 u 后 RCV 变宽（u=1 → 13.87；u=5 → 19.4）" {
  match @labguard.rcv_uncertainty(4.8, 1.0, 1.0, 1.96) {
    Some(v) => assert_true(v > 13.8 && v < 14.0)
    None => fail("应返回 Some")
  }
  match @labguard.rcv_uncertainty(4.8, 1.0, 5.0, 1.96) {
    Some(v) => assert_true(v > 19.0 && v < 19.8)
    None => fail("应返回 Some")
  }
  // 非法
  assert_true(@labguard.rcv_uncertainty(-1.0, 1.0, 0.0, 1.96) is None)
  assert_true(@labguard.rcv_uncertainty(4.8, -1.0, 0.0, 1.96) is None)
  assert_true(@labguard.rcv_uncertainty(4.8, 1.0, -0.5, 1.96) is None)
  assert_true(@labguard.rcv_uncertainty(4.8, 1.0, 0.0, 0.0) is None)
}

///|
test "standard_uncertainty：U_rel=10%, k=2 → u=5%；非法 → None" {
  assert_true(@labguard.standard_uncertainty(10.0, 2.0) == Some(5.0))
  assert_true(@labguard.standard_uncertainty(-1.0, 2.0) is None)
  assert_true(@labguard.standard_uncertainty(10.0, 0.0) is None)
}

///|
test "rcv_inflation：u=2 → 膨胀 8%；u=0 → 0%；经典 RCV=0 → None" {
  match @labguard.rcv_inflation(4.8, 1.0, 2.0, 1.96) {
    Some(v) => assert_true(v > 7.5 && v < 8.5)
    None => fail("应返回 Some")
  }
  match @labguard.rcv_inflation(4.8, 1.0, 0.0, 1.96) {
    Some(v) => assert_true(v == 0.0)
    None => fail("应返回 Some")
  }
  assert_true(@labguard.rcv_inflation(0.0, 0.0, 1.0, 1.96) is None)
  assert_true(@labguard.rcv_inflation(-1.0, 1.0, 0.0, 1.96) is None)
}
