# labguard 快速上手（可运行示例）

> 本文件里的 `mbt check` 代码块会被 `moon check` / `moon test` 真实检查（MoonBit 的 `.mbt.md` 约定）。

```mbt check
///|
/// 1) 单条判定：低 / 正常 / 高（开闭边界严格区分）
test "快速上手-判定" {
  assert_eq(
    @labguard.judge_value(3.49, @labguard.Between(3.5, 5.5)),
    @labguard.LowN,
  )
  assert_eq(
    @labguard.judge_value(3.5, @labguard.Between(3.5, 5.5)),
    @labguard.NormalN,
  )
  assert_eq(
    @labguard.judge_value(5.51, @labguard.Between(3.5, 5.5)),
    @labguard.HighN,
  )
  // <5.0 vs <=5.0 在 5.0 处结论不同
  assert_eq(
    @labguard.judge_value(5.0, @labguard.AtMost(5.0, false)),
    @labguard.HighN,
  )
  assert_eq(
    @labguard.judge_value(5.0, @labguard.AtMost(5.0, true)),
    @labguard.NormalN,
  )
}

///|
/// 2) 一条输入 → 判定 + 危急值（含单位换算）
test "快速上手-危急值" {
  let r = @labguard.assess_critical({
    name: "血糖",
    value: "500",
    unit: "mg/dL",
    range: "70-99",
  })
  match r.hit {
    Some(h) => {
      assert_eq(h.rule_id, "glucose")
      assert_true(h.reason.contains("换算为")) // 500 mg/dL = 27.75 mmol/L
    }
    None => fail("应命中危急值")
  }
}

///|
/// 3) 单位不匹配 → 不猜，返回 verify
test "快速上手-需核实" {
  let r = @labguard.assess_critical({
    name: "血钾",
    value: "2.5",
    unit: "g/dL",
    range: "3.5-5.5",
  })
  assert_eq(r.hit, None)
  assert_true(r.verify is Some(_)) // 「单位与血钾不匹配，请核实」
}

///|
/// 4) 批量文本 → 报告（三种格式）
test "快速上手-报告" {
  let items = @labguard.parse_items(
    "血钾 | 6.8 | mmol/L | 3.5-5.5\n血钠 | 140 | mmol/L | 137-147\n",
  )
  let report = @labguard.analyze(items)
  assert_eq(report.criticals.length(), 1)
  assert_true(@labguard.report_to_text(report).contains("共 2 项"))
  assert_true(
    @labguard.report_to_markdown(report).contains(
      "| 血钾 | 6.8 | mmol/L | 3.5-5.5 | 高↑ |",
    ),
  )
}

///|
/// 5) 中国参考区间表：按年龄 × 性别查（WS/T 404 / 780）
test "快速上手-国标区间" {
  match @labguard.lookup_interval("肌酐", 17.0, @labguard.Female) {
    Some(r) => {
      assert_eq(r.low, 39.0)
      assert_eq(r.high, 76.0)
      assert_eq(r.source, "WS/T 780-2021")
    }
    None => fail("应有记录")
  }
}

///|
/// 6) 临床计算：eGFR（CKD-EPI 2021）
test "快速上手-eGFR" {
  match @labguard.ckd_epi_2021(80.0, 40.0, @labguard.Male) {
    Some(r) => {
      assert_true(r.egfr > 109.0 && r.egfr < 111.0) // ≈110
      assert_true(r.stage.contains("G1"))
    }
    None => fail("应返回 Some")
  }
}

///|
/// 7) RCV：这次 vs 上次变化是否显著
test "快速上手-RCV" {
  match @labguard.delta_check(4.0, 4.8, 1.0, 4.8, 1.96) {
    Some(r) => {
      assert_true(r.significant) // 4.0→4.8 涨 20% > RCV 13.59%
      assert_eq(r.direction, "up")
    }
    None => fail("应返回 Some")
  }
}

///|
/// 8) WS/T 402 验证：20 名 ≤2 个超出 → 通过
test "快速上手-验证区间" {
  let samples : Array[Double] = [
    4.0, 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 4.7, 4.8, 4.9, 3.6, 3.7, 3.8, 3.9, 4.0, 4.1,
    4.2, 4.3, 4.4, 5.5,
  ]
  let r = @labguard.validate_interval(samples, 3.5, 5.3)
  assert_eq(r.n, 20)
  assert_true(r.pass)
}
```
