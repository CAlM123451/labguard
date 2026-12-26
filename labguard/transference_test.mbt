// 参考区间转应用验证（CLSI EP28-A3c）测试。

///|
test "transference_verdict：n=20 的 e<=2 接受 / 3-4 再测 / >4 拒绝" {
  assert_true(@labguard.transference_verdict(0, 20) == Some(@labguard.Accept))
  assert_true(@labguard.transference_verdict(2, 20) == Some(@labguard.Accept))
  assert_true(@labguard.transference_verdict(3, 20) == Some(@labguard.Recheck))
  assert_true(@labguard.transference_verdict(4, 20) == Some(@labguard.Recheck))
  assert_true(@labguard.transference_verdict(5, 20) == Some(@labguard.Reject))
  assert_true(@labguard.transference_verdict(20, 20) == Some(@labguard.Reject))
}

///|
test "transference_verdict：n≠20 时按 ≤10% 口径（接受/拒绝）；非法 → None" {
  // n=40: e<=4 接受（4/40=10%），e=5 拒绝
  assert_true(@labguard.transference_verdict(4, 40) == Some(@labguard.Accept))
  assert_true(@labguard.transference_verdict(5, 40) == Some(@labguard.Reject))
  // n=100: e=10 接受
  assert_true(@labguard.transference_verdict(10, 100) == Some(@labguard.Accept))
  assert_true(@labguard.transference_verdict(11, 100) == Some(@labguard.Reject))
  // 非法
  assert_true(@labguard.transference_verdict(-1, 20) is None)
  assert_true(@labguard.transference_verdict(21, 20) is None)
  assert_true(@labguard.transference_verdict(0, 0) is None)
}

///|
test "accept_probability：p_out=0.05 → 0.9245；0.10 → 0.6769；0.20 → 0.2061" {
  match @labguard.accept_probability(0.05, 20) {
    Some(p) => assert_true(p > 0.92 && p < 0.93)
    None => fail("应返回 Some")
  }
  match @labguard.accept_probability(0.10, 20) {
    Some(p) => assert_true(p > 0.67 && p < 0.68)
    None => fail("应返回 Some")
  }
  match @labguard.accept_probability(0.20, 20) {
    Some(p) => assert_true(p > 0.20 && p < 0.21)
    None => fail("应返回 Some")
  }
  // p_out=0 → 一定接受（e=0）
  match @labguard.accept_probability(0.0, 20) {
    Some(p) => assert_true(p > 0.999)
    None => fail("应返回 Some")
  }
  // 非法
  assert_true(@labguard.accept_probability(-0.1, 20) is None)
  assert_true(@labguard.accept_probability(1.1, 20) is None)
  assert_true(@labguard.accept_probability(0.1, 0) is None)
}

///|
test "trans_text：三种判定都有中文文本" {
  assert_true(@labguard.trans_text(@labguard.Accept).contains("接受"))
  assert_true(@labguard.trans_text(@labguard.Recheck).contains("再测"))
  assert_true(@labguard.trans_text(@labguard.Reject).contains("拒绝"))
}
