// 个体化参考区间（PRI）+ EWMA + 趋势评分 测试：期望值用 Python 独立复算。

///|
test "personalized_interval：history 均值 ± Z·√(CVa²+CVi²)·均值" {
  // Python: mean=4.08, rel=0.04904, z=1.96 → low=3.6879, high=4.4721
  match
    @labguard.personalized_interval([4.0, 4.1, 4.2, 4.1, 4.0], 1.0, 4.8, 1.96) {
    Some(p) => {
      assert_true(p.center > 4.07 && p.center < 4.09)
      assert_true(p.low > 3.68 && p.low < 3.70)
      assert_true(p.high > 4.46 && p.high < 4.48)
      assert_eq(p.n, 5)
    }
    None => fail("应返回 Some")
  }
  // 历史不足 2 个 → None
  assert_true(@labguard.personalized_interval([4.0], 1.0, 4.8, 1.96) is None)
  // 非法值
  assert_true(
    @labguard.personalized_interval([4.0, 0.0], 1.0, 4.8, 1.96) is None,
  )
}

///|
test "ewma_setpoint：alpha=0.3，[4.0,4.4,4.8] → 4.324" {
  match @labguard.ewma_setpoint([4.0, 4.4, 4.8], 0.3) {
    Some(s) => assert_true(s > 4.32 && s < 4.33)
    None => fail("应返回 Some")
  }
  assert_true(@labguard.ewma_setpoint([], 0.3) is None)
  assert_true(@labguard.ewma_setpoint([4.0], 0.0) is None)
  assert_true(@labguard.ewma_setpoint([4.0], 1.5) is None)
}

///|
test "pri_verdict：当前值在个体化区间外 → low/high；内 → in" {
  let h : Array[Double] = [4.0, 4.1, 4.2, 4.1, 4.0]
  assert_eq(@labguard.pri_verdict(4.1, h, 1.0, 4.8, 1.96), Some("in"))
  // 4.6 > 4.4721 → high
  assert_eq(@labguard.pri_verdict(4.6, h, 1.0, 4.8, 1.96), Some("high"))
  // 3.5 < 3.6879 → low
  assert_eq(@labguard.pri_verdict(3.5, h, 1.0, 4.8, 1.96), Some("low"))
  assert_eq(@labguard.pri_verdict(4.1, [4.0], 1.0, 4.8, 1.96), None)
}

///|
test "trend_score：严格上升 4 点 → 100 分（M=1, A 钳到 1）" {
  match @labguard.trend_score([4.0, 4.2, 4.4, 4.6], 1.0, 4.8, 1.96) {
    Some(s) => assert_true(s > 99.0 && s <= 100.0)
    None => fail("应返回 Some")
  }
}

///|
test "trend_score：锯齿 [4.0,4.1,4.0,4.1] → 非单调，分数低" {
  // S=2, pairs=6 → M=0.333；首末变化 2.5%，denom=9.604 → A=0.2603 → score=100*(0.5*0.333+0.5*0.2603)=29.7
  match @labguard.trend_score([4.0, 4.1, 4.0, 4.1], 1.0, 4.8, 1.96) {
    Some(s) => assert_true(s > 28.0 && s < 32.0)
    None => fail("应返回 Some")
  }
}

///|
test "trend_score：边界（n<3 / 负值 / 非法参数）→ None" {
  assert_true(@labguard.trend_score([4.0, 4.1], 1.0, 4.8, 1.96) is None)
  assert_true(@labguard.trend_score([0.0, 4.1, 4.2], 1.0, 4.8, 1.96) is None)
  assert_true(@labguard.trend_score([4.0, 4.1, 4.2], -1.0, 4.8, 1.96) is None)
}

///|
test "trend_score：下降趋势（S<0 → 取绝对值；change<0 → 取 |change|）" {
  // [4.6,4.4,4.2,4.0] 严格下降 → S=-6, M=1；首末变化 -13.04% → A=13.04/9.604=1(clamp) → 100
  match @labguard.trend_score([4.6, 4.4, 4.2, 4.0], 1.0, 4.8, 1.96) {
    Some(s) => assert_true(s > 99.0 && s <= 100.0)
    None => fail("应返回 Some")
  }
  // 缓降 [4.0, 3.98, 3.96, 3.94]：change=-1.5% → A=1.5/9.604=0.1562 → score=100*(0.5*1+0.5*0.1562)=57.8
  match @labguard.trend_score([4.0, 3.98, 3.96, 3.94], 1.0, 4.8, 1.96) {
    Some(s) => assert_true(s > 55.0 && s < 60.0)
    None => fail("应返回 Some")
  }
}

///|
test "trend_score：CVa=CVi=0 → denom=0 → A 取 0（不除零）" {
  match @labguard.trend_score([4.0, 4.2, 4.4], 0.0, 0.0, 1.96) {
    Some(s) => assert_true(s >= 0.0 && s <= 100.0)
    None => fail("应返回 Some")
  }
}
