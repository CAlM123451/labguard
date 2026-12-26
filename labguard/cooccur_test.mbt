// 异常共现贝叶斯（Co-occurrence Bayes）测试。

///|
test "cooccur_suggest：ALT 异常 → 建议 AST（lift 6.22 最高）" {
  let rows = @labguard.cooccur_suggest(["ALT"], 5, 2.0)
  assert_true(rows.length() >= 1)
  assert_eq(rows[0].b, "AST")
  assert_true(rows[0].lift > 6.0)
  assert_true(rows[0].p_b_given_a > 50.0)
}

///|
test "cooccur_suggest：已知异常不重复返回自己；min_lift 过滤" {
  let rows = @labguard.cooccur_suggest(["血清钠"], 10, 2.0)
  assert_true(rows.length() == 1) // 只有 氯
  assert_eq(rows[0].b, "血清氯")
  // min_lift 高 → 过滤掉
  let none = @labguard.cooccur_suggest(["血清钠"], 10, 99.0)
  assert_eq(none.length(), 0)
}

///|
test "cooccur_suggest：多个异常 → 去重且按 lift 降序；top_n 限制" {
  let rows = @labguard.cooccur_suggest(["ALT", "AST"], 10, 2.0)
  assert_true(rows.length() >= 2)
  // ALT→AST 与 AST→ALT 互指：已知里已含对方 → 不返回
  for r in rows {
    assert_true(r.b != "ALT" && r.b != "AST")
  }
  // 按 lift 降序
  for i in 1..<rows.length() {
    assert_true(rows[i - 1].lift >= rows[i].lift)
  }
  // top_n = 1 只返回 1 条
  assert_eq(@labguard.cooccur_suggest(["ALT", "AST"], 1, 2.0).length(), 1)
}

///|
test "cooccur_text：含「已知异常」与「建议看」文案" {
  let rows = @labguard.cooccur_suggest(["ALT"], 3, 2.0)
  let t = @labguard.cooccur_text(["ALT"], rows)
  assert_true(t.contains("已知异常 1 项"))
  assert_true(t.contains("建议看"))
  assert_true(t.contains("lift="))
}

///|
test "cooccur_suggest：未知项目 → 空" {
  assert_eq(@labguard.cooccur_suggest(["不存在"], 5, 2.0).length(), 0)
}

///|
test "cooccur_suggest：乱序输入 → 插入排序移位（ALT+血清钠：lift 6.22/2.89/4.86）" {
  let rows = @labguard.cooccur_suggest(["ALT", "血清钠"], 10, 2.0)
  assert_eq(rows.length(), 3)
  // 排序后应为 6.22 → 4.86 → 2.89
  assert_true(rows[0].lift > 6.0)
  assert_true(rows[1].lift > 4.0 && rows[1].lift < 5.0)
  assert_true(rows[2].lift < 3.0)
}

///|
test "cooccur_suggest：真乱序（AST→GGT 2.22 在 磷→ALP 2.72 之前）→ 触发插入排序移位" {
  let rows = @labguard.cooccur_suggest(["AST", "磷"], 10, 2.0)
  // rows 初始顺序: AST→ALT 6.22, AST→GGT 2.22, 磷→ALP 2.72（磷→总钙 1.99 < min_lift 2.0 被滤）
  // 插入排序 2.72 > 2.22 → 移位；长度 3
  assert_eq(rows.length(), 3)
  assert_true(rows[0].lift > 6.0)
  assert_true(rows[1].lift > 2.7 && rows[1].lift < 2.8)
  assert_true(rows[2].lift > 2.2 && rows[2].lift < 2.3)
}
