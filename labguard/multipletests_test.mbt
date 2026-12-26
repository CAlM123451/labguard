// 多重检验校正测试。

///|
test "prob_any_abnormal：k=1→5%；k=5→22.6%；k=10→40.1%；k=17→58.2%；k=20→64.2%" {
  match @labguard.prob_any_abnormal(1, 0.05) {
    Some(v) => assert_true(v > 0.049 && v < 0.051)
    None => fail("应返回 Some")
  }
  match @labguard.prob_any_abnormal(5, 0.05) {
    Some(v) => assert_true(v > 0.22 && v < 0.23)
    None => fail("应返回 Some")
  }
  match @labguard.prob_any_abnormal(10, 0.05) {
    Some(v) => assert_true(v > 0.395 && v < 0.405)
    None => fail("应返回 Some")
  }
  match @labguard.prob_any_abnormal(17, 0.05) {
    Some(v) => assert_true(v > 0.575 && v < 0.59)
    None => fail("应返回 Some")
  }
  match @labguard.prob_any_abnormal(20, 0.05) {
    Some(v) => assert_true(v > 0.635 && v < 0.65)
    None => fail("应返回 Some")
  }
  // 非法
  assert_true(@labguard.prob_any_abnormal(-1, 0.05) is None)
  assert_true(@labguard.prob_any_abnormal(5, -0.1) is None)
  assert_true(@labguard.prob_any_abnormal(5, 1.1) is None)
}

///|
test "bonferroni_threshold：α=0.05, k=10 → 0.005；非法 → None" {
  match @labguard.bonferroni_threshold(0.05, 10) {
    Some(v) => assert_true(v > 0.0049 && v < 0.0051)
    None => fail("应返回 Some")
  }
  assert_true(@labguard.bonferroni_threshold(0.05, 0) is None)
  assert_true(@labguard.bonferroni_threshold(0.0, 10) is None)
  assert_true(@labguard.bonferroni_threshold(1.0, 10) is None)
}

///|
test "bh_adjust：[0.01,0.04,0.03,0.2] → [0.04,0.053,0.053,0.2]（BH-FDR）" {
  let q = @labguard.bh_adjust([0.01, 0.04, 0.03, 0.2])
  assert_eq(q.length(), 4)
  assert_true(q[0] > 0.039 && q[0] < 0.041)
  assert_true(q[1] > 0.052 && q[1] < 0.054)
  assert_true(q[2] > 0.052 && q[2] < 0.054)
  assert_true(q[3] > 0.199 && q[3] < 0.201)
  // 空
  assert_eq(@labguard.bh_adjust([]).length(), 0)
  // 全 0 → 0
  let q0 = @labguard.bh_adjust([0.0, 0.0])
  assert_true(q0[0] == 0.0 && q0[1] == 0.0)
  // 已经有序 / clamp 到 1
  let q1 = @labguard.bh_adjust([0.9, 0.95])
  assert_true(q1[0] <= 1.0 && q1[1] <= 1.0)
}

///|
test "bh_adjust：大 p 值（0.99）→ cand>1.0 钳位到 1.0" {
  let q = @labguard.bh_adjust([0.99, 0.995])
  assert_true(q[0] <= 1.0 && q[0] > 0.99)
  assert_true(q[1] <= 1.0)
}
