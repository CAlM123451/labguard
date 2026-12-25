// 性能基准（moon bench）：用 @bench.T 的 bench 测试块测量核心路径耗时。
// 运行：`moon bench --target native -p CAlM123451/labguard/labguard`

///|
test "bench: 核心路径吞吐" (b : @bench.T) {
  let items = @labguard.parse_items(
    "血钾 | 6.8 | mmol/L | 3.5-5.5\n血钠 | 140 | mmol/L | 137-147\n肌酐 | 850 | μmol/L | 57-111\n血糖 | 500 | mg/dL | 70-99\n肌钙蛋白I | 0.6 | ng/mL | <0.04\n",
  )
  let r = @labguard.Between(3.5, 5.5)
  b.bench(name="parse_range x1000", count=10, fn() {
    for i = 0; i < 1000; i = i + 1 {
      b.keep(@labguard.parse_range("3.5-5.5"))
    }
  })
  b.bench(name="judge_value x1000", count=10, fn() {
    for i = 0; i < 1000; i = i + 1 {
      b.keep(@labguard.judge_value(6.8, r))
    }
  })
  b.bench(name="assess_critical x1000", count=10, fn() {
    for i = 0; i < 1000; i = i + 1 {
      b.keep(
        @labguard.assess_critical({
          name: "血钾",
          value: "6.8",
          unit: "mmol/L",
          range: "3.5-5.5",
        }),
      )
    }
  })
  b.bench(name="analyze 5 items x100", count=10, fn() {
    for i = 0; i < 100; i = i + 1 {
      b.keep(@labguard.analyze(items))
    }
  })
  b.bench(name="lookup_interval x1000", count=10, fn() {
    for i = 0; i < 1000; i = i + 1 {
      b.keep(@labguard.lookup_interval("肌酐", 30.0, @labguard.Male))
    }
  })
  b.bench(name="ckd_epi_2021 x1000", count=10, fn() {
    for i = 0; i < 1000; i = i + 1 {
      b.keep(@labguard.ckd_epi_2021(80.0, 40.0, @labguard.Male))
    }
  })
}
