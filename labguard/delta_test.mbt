// RCV / delta check 测试：期望值用 Python 独立复算（math.sqrt(2)*z*sqrt(cva²+cvi²)）。

///|
test "rcv_percent：血钾 CVa 1.0%、CVi 4.8%、Z 1.96 → 13.59%" {
  // Python: sqrt(2)*1.96*sqrt(1+23.04) = 13.590589...
  match @labguard.rcv_percent(1.0, 4.8, 1.96) {
    Some(x) => assert_true(x > 13.5 && x < 13.7)
    None => fail("应返回 Some")
  }
}

///|
test "rcv_percent：肌酐 CVa 1.6%、CVi 5.9%、Z 1.96 → 16.94%" {
  match @labguard.rcv_percent(1.6, 5.9, 1.96) {
    Some(x) => assert_true(x > 16.8 && x < 17.1)
    None => fail("应返回 Some")
  }
}

///|
test "rcv_percent：单侧 95% Z=1.65 更小" {
  let two = @labguard.rcv_percent(1.0, 4.8, @labguard.z_two_sided_95())
  let one = @labguard.rcv_percent(1.0, 4.8, @labguard.z_one_sided_95())
  match (two, one) {
    (Some(a), Some(b)) => assert_true(b < a)
    _ => fail("应返回 Some")
  }
}

///|
test "rcv_percent：非法输入返回 None" {
  assert_true(@labguard.rcv_percent(-1.0, 4.8, 1.96) is None)
  assert_true(@labguard.rcv_percent(1.0, 4.8, 0.0) is None)
}

///|
test "delta_check：血钾 4.0 → 4.5（+12.5%）vs RCV 13.59% → 未超" {
  // 变化 12.5% < 13.59% → 不显著
  match @labguard.delta_check(4.0, 4.5, 1.0, 4.8, 1.96) {
    Some(r) => {
      assert_true(r.change_percent > 12.0 && r.change_percent < 13.0)
      assert_eq(r.direction, "up")
      assert_false(r.significant)
    }
    None => fail("应返回 Some")
  }
}

///|
test "delta_check：血钾 4.0 → 4.8（+20%）超过 RCV 13.59% → 显著" {
  match @labguard.delta_check(4.0, 4.8, 1.0, 4.8, 1.96) {
    Some(r) => {
      assert_true(r.change_percent > 19.0 && r.change_percent < 21.0)
      assert_eq(r.direction, "up")
      assert_true(r.significant)
    }
    None => fail("应返回 Some")
  }
}

///|
test "delta_check：下降方向（4.8 → 4.0，-16.7%）显著为 down" {
  match @labguard.delta_check(4.8, 4.0, 1.0, 4.8, 1.96) {
    Some(r) => {
      assert_true(r.change_percent < 0.0)
      assert_eq(r.direction, "down")
      assert_true(r.significant)
    }
    None => fail("应返回 Some")
  }
}

///|
test "delta_check：非法输入返回 None" {
  assert_true(@labguard.delta_check(0.0, 4.5, 1.0, 4.8, 1.96) is None)
  assert_true(@labguard.delta_check(4.0, -1.0, 1.0, 4.8, 1.96) is None)
}

///|
test "cvi_of：常见项目有文献近似值，未收录返回 None" {
  assert_true(@labguard.cvi_of("血钾") is Some(_))
  assert_true(@labguard.cvi_of("肌酐") is Some(_))
  assert_true(@labguard.cvi_of("血糖") is Some(_))
  assert_true(@labguard.cvi_of("不存在项目") is None)
}
