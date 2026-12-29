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

///|
test "cvi_of：其余项目（钠/钙/血小板/白蛋白/尿素/尿酸/ALT/AST/乳酸/总胆红素/血氯）" {
  assert_eq(@labguard.cvi_of("血钠"), Some(1.0))
  assert_eq(@labguard.cvi_of("血钙"), Some(2.3))
  assert_eq(@labguard.cvi_of("血小板"), Some(9.6))
  assert_eq(@labguard.cvi_of("白蛋白"), Some(2.6))
  assert_eq(@labguard.cvi_of("尿素"), Some(12.3))
  assert_eq(@labguard.cvi_of("尿酸"), Some(8.6))
  assert_eq(@labguard.cvi_of("ALT"), Some(15.3))
  assert_eq(@labguard.cvi_of("AST"), Some(12.0))
  assert_eq(@labguard.cvi_of("乳酸"), Some(8.0))
  assert_eq(@labguard.cvi_of("总胆红素"), Some(19.3))
  assert_eq(@labguard.cvi_of("血氯"), Some(1.5))
}

///|
test "delta_check：变化为 0 → direction none，不显著" {
  match @labguard.delta_check(4.0, 4.0, 1.0, 4.8, 1.96) {
    Some(r) => {
      assert_eq(r.change_percent, 0.0)
      assert_eq(r.direction, "none")
      assert_false(r.significant)
    }
    None => fail("应返回 Some")
  }
}

///|
test "delta_check：CVa 为负（非法）→ None" {
  assert_true(@labguard.delta_check(4.0, 4.5, -1.0, 4.8, 1.96) is None)
}

///|
test "cvi_of：血红蛋白 / 白细胞" {
  assert_eq(@labguard.cvi_of("血红蛋白"), Some(2.7))
  assert_eq(@labguard.cvi_of("白细胞"), Some(11.1))
  assert_eq(@labguard.cvi_of("甘油三酯"), Some(12.0))
  assert_eq(@labguard.cvi_of("中性粒细胞绝对值"), Some(14.0))
  assert_eq(@labguard.cvi_of("ANC"), Some(14.0))
}

///|
test "bayesian_rcv_probability：20% 变化 vs σ（CVa1,CVi4.8）→ 概率约 0.0039" {
  // Python: 1 - erf(z/√2), z = 20/√(2*(1+23.04)) → 0.003922
  match @labguard.bayesian_rcv_probability(20.0, 1.0, 4.8) {
    Some(p) => assert_true(p > 0.003 && p < 0.005)
    None => fail("应返回 Some")
  }
}

///|
test "bayesian_rcv_probability：变化 0 → 概率 1（无变化最可能）" {
  match @labguard.bayesian_rcv_probability(0.0, 1.0, 4.8) {
    Some(p) => assert_true(p > 0.99)
    None => fail("应返回 Some")
  }
}

///|
test "bayesian_rcv_probability：RCV 附近（13.59%）→ 概率约 0.05" {
  match @labguard.bayesian_rcv_probability(13.59, 1.0, 4.8) {
    Some(p) => assert_true(p > 0.04 && p < 0.06)
    None => fail("应返回 Some")
  }
}

///|
test "bayesian_rcv_probability：非法输入 → None" {
  assert_true(@labguard.bayesian_rcv_probability(10.0, -1.0, 4.8) is None)
  assert_true(@labguard.bayesian_rcv_probability(10.0, 1.0, -1.0) is None)
  assert_true(@labguard.bayesian_rcv_probability(10.0, 200.0, 4.8) is None)
}

///|
test "bayesian_rcv_probability：变化越大 → 概率越小（单调）" {
  let a = @labguard.bayesian_rcv_probability(5.0, 1.0, 4.8)
  let b = @labguard.bayesian_rcv_probability(20.0, 1.0, 4.8)
  let c = @labguard.bayesian_rcv_probability(50.0, 1.0, 4.8)
  match (a, b, c) {
    (Some(x), Some(y), Some(z)) => assert_true(x > y && y > z)
    _ => fail("应返回 Some")
  }
}

///|
test "rcv_sensitivity：CVi 从 2 到 8 的 RCV 单调递增" {
  let vals : Array[Double] = [2.0, 4.0, 4.8, 6.0, 8.0]
  match @labguard.rcv_sensitivity(1.0, vals, 1.96) {
    Some(list) => {
      assert_eq(list.length(), 5)
      let v0 = list[0].0
      assert_eq(v0, 2.0)
      for i in 1..<5 {
        assert_true(list[i].1 > list[i - 1].1)
      }
    }
    None => fail("应返回 Some")
  }
}

///|
test "rcv_sensitivity：非法输入 → None" {
  let empty : Array[Double] = []
  assert_true(@labguard.rcv_sensitivity(1.0, empty, 1.96) is None)
  let neg : Array[Double] = [2.0, -1.0]
  assert_true(@labguard.rcv_sensitivity(1.0, neg, 1.96) is None)
  assert_true(@labguard.rcv_sensitivity(1.0, [4.8], 0.0) is None)
}

///|
test "bayesian_rcv_probability：负变化（下降）也走同一 |变化| 分支" {
  match @labguard.bayesian_rcv_probability(-20.0, 1.0, 4.8) {
    Some(p) => assert_true(p > 0.003 && p < 0.005)
    None => fail("应返回 Some")
  }
}

///|
test "bayesian_rcv_probability：极小 sigma（CVa=CVi=0）→ None（避免除零）" {
  assert_true(@labguard.bayesian_rcv_probability(10.0, 0.0, 0.0) is None)
}

///|
test "bayesian_rcv_probability：CVa 超 100 → None（走 cva>100 分支）" {
  assert_true(@labguard.bayesian_rcv_probability(10.0, 105.0, 4.8) is None)
  assert_true(@labguard.bayesian_rcv_probability(10.0, 1.0, 105.0) is None)
}
