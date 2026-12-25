// 报告汇总与输出测试。

///|
fn sample_items() -> Array[@labguard.LabItem] {
  [
    { name: "血钾", value: "6.8", unit: "mmol/L", range: "3.5-5.5", },
    { name: "血钠", value: "140", unit: "mmol/L", range: "137-147", },
    { name: "血红蛋白", value: "92", unit: "g/L", range: "130-175", },
    { name: "肌钙蛋白I", value: "0.6", unit: "ng/mL", range: "", },
    { name: "C反应蛋白", value: "待复查", unit: "mg/L", range: "0-10", },
  ]
}

///|
test "analyze 汇总计数" {
  let r = @labguard.analyze(sample_items())
  assert_eq(r.total, 5)
  assert_eq(r.normal_count, 1)
  assert_eq(r.high_count, 1)
  assert_eq(r.low_count, 1)
  assert_eq(r.unknown_count, 2)
  assert_eq(r.criticals.length(), 1)
  assert_eq(r.criticals[0].rule_id, "potassium")
  assert_eq(r.verifies.length(), 1)
}

///|
test "analyze 空输入" {
  let r = @labguard.analyze([])
  assert_eq(r.total, 0)
  assert_eq(r.criticals.length(), 0)
  assert_eq(r.verifies.length(), 0)
}

///|
fn parse_json(text : String) -> @json.Json? {
  Some(@json.parse(text)) catch {
    _ => None
  }
}

///|
test "report_to_json 结构合法且可解析" {
  let r = @labguard.analyze(sample_items())
  let text = @labguard.report_to_json(r)
  assert_true(@json.valid(text))
  match parse_json(text) {
    Some(Object(m)) => {
      assert_true(m.contains("items"))
      assert_true(m.contains("summary"))
      assert_true(m.contains("criticals"))
      assert_true(m.contains("verifies"))
    }
    _ => fail("根节点应为对象")
  }
}

///|
test "report_to_json 的 summary 数值正确" {
  let r = @labguard.analyze(sample_items())
  match parse_json(@labguard.report_to_json(r)) {
    Some(Object(root)) =>
      match root.get("summary") {
        Some(Object(s)) =>
          match (s.get("total"), s.get("critical")) {
            (Some(Number(t, ..)), Some(Number(c, ..))) => {
              assert_eq(t, 5.0)
              assert_eq(c, 1.0)
            }
            _ => fail("summary 字段类型不符")
          }
        _ => fail("summary 应为对象")
      }
    _ => fail("JSON 解析失败")
  }
}

///|
test "report_to_text 包含关键行" {
  let r = @labguard.analyze(sample_items())
  let text = @labguard.report_to_text(r)
  assert_true(text.contains("共 5 项"))
  assert_true(text.contains("危急值 1 项"))
  assert_true(text.contains("血钾"))
  assert_true(text.contains("需核实 1 项"))
  assert_true(text.contains("无法判定"))
}
