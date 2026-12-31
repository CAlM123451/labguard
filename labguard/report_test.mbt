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

///|
test "report_to_text 无危急值时输出「危急值 0 项」" {
  let r = @labguard.analyze([
    @labguard.LabItem::{
      name: "血钠",
      value: "140",
      unit: "mmol/L",
      range: "137-147",
    },
  ])
  let text = @labguard.report_to_text(r)
  assert_true(text.contains("危急值 0 项"))
}

///|
test "fill_ranges_from_standard：空 range 补全；异量纲不直接比较" {
  let items : Array[@labguard.LabItem] = [
    { name: "血清钾", value: "5.9", unit: "mmol/L", range: "", },
    { name: "血清钠", value: "140", unit: "mmol/L", range: "130-150", },
    { name: "不存在项目", value: "1", unit: "x", range: "", },
    { name: "血糖", value: "100", unit: "mg/dL", range: "", },
  ]
  let filled = @labguard.fill_ranges_from_standard(items, 30.0, @labguard.Male)
  assert_eq(filled.length(), 4)
  // 血清钾补成 3.5-5.3（WS/T 404.3）
  assert_eq(filled[0].range, "3.5-5.3")
  // 已填 range 的保持原样
  assert_eq(filled[1].range, "130-150")
  // 表里没有的保持空
  assert_eq(filled[2].range, "")
  // 100 mg/dL 不能直接和 mmol/L 的 3.9-6.1 比较；保持无法判定而非误判高。
  assert_eq(filled[3].range, "")
  assert_true(@labguard.judge_item(filled[3]) is None)
}

///|
test "fill_ranges_from_standard：按年龄性别查（儿童/女性）" {
  let items : Array[@labguard.LabItem] = [
    { name: "肌酐", value: "60", unit: "μmol/L", range: "", },
  ]
  let filled = @labguard.fill_ranges_from_standard(
    items,
    17.0,
    @labguard.Female,
  )
  assert_eq(filled[0].range, "39-76")
}

///|
test "report_to_json_with_derived：根对象含 derived 且 JSON 合法" {
  let items : Array[@labguard.LabItem] = [
    { name: "肌酐", value: "80", unit: "μmol/L", range: "57-97", },
    { name: "总钙", value: "2.20", unit: "mmol/L", range: "2.11-2.52", },
    { name: "白蛋白", value: "30", unit: "g/L", range: "40-55", },
  ]
  let r = @labguard.analyze(items)
  let d = @labguard.derive_notes(items, Some(40.0), Some(@labguard.Male))
  let s = @labguard.report_to_json_with_derived(r, d)
  assert_true(@json.valid(s))
  match (Some(@json.parse(s)) catch { _ => None }) {
    Some(Object(root)) => {
      assert_true(root.contains("derived"))
      assert_true(root.contains("items"))
      assert_true(root.contains("summary"))
    }
    _ => fail("根应为对象")
  }
}

///|
test "analyze：血钾 5.9 未越危急值但进入 proximities（CPS 预警）" {
  let items : Array[@labguard.LabItem] = [
    { name: "血钾", value: "5.9", unit: "mmol/L", range: "3.5-5.3", },
  ]
  let r = @labguard.analyze(items)
  assert_eq(r.criticals.length(), 0)
  assert_eq(r.proximities.length(), 1)
  assert_true(r.proximities[0].contains("RCV 步距"))
  // text 报告含 CPS 段
  assert_true(@labguard.report_to_text(r).contains("危急值临近（CPS）"))
}

///|
test "analyze：正常值（血钾 4.0）不进 proximities；危急值（6.8）不重复进 proximities" {
  let normal : Array[@labguard.LabItem] = [
    { name: "血钾", value: "4.0", unit: "mmol/L", range: "3.5-5.3", },
  ]
  let r1 = @labguard.analyze(normal)
  assert_eq(r1.proximities.length(), 0)
  let crit : Array[@labguard.LabItem] = [
    { name: "血钾", value: "6.8", unit: "mmol/L", range: "3.5-5.3", },
  ]
  let r2 = @labguard.analyze(crit)
  assert_eq(r2.criticals.length(), 1)
  assert_eq(r2.proximities.length(), 0)
}

///|
test "report_to_slip：化验单样式（含 !! 危急值、↑↓、正常）" {
  let items : Array[@labguard.LabItem] = [
    { name: "血钾", value: "6.8", unit: "mmol/L", range: "3.5-5.5", },
    { name: "血钠", value: "140", unit: "mmol/L", range: "137-147", },
    { name: "血红蛋白", value: "92", unit: "g/L", range: "130-175", },
    { name: "C反应蛋白", value: "待复查", unit: "mg/L", range: "0-10", },
  ]
  let s = @labguard.report_to_slip(@labguard.analyze(items))
  assert_true(s.contains("检验结果判定单"))
  assert_true(s.contains("血钾\t6.8\tmmol/L\t3.5-5.5\t↑ !!"))
  assert_true(s.contains("血钠\t140\tmmol/L\t137-147\t正常"))
  assert_true(s.contains("血红蛋白\t92\tg/L\t130-175\t↓"))
  assert_true(s.contains("C反应蛋白\t待复查\tmg/L\t0-10\t?"))
  assert_true(s.contains("危急值 1"))
}

///|
test "item_arrow：高↑ / 低↓ / 正常空 / 无法判定?" {
  let items : Array[@labguard.LabItem] = [
    { name: "血钾", value: "6.8", unit: "mmol/L", range: "3.5-5.5", },
    { name: "血钠", value: "140", unit: "mmol/L", range: "137-147", },
    { name: "血红蛋白", value: "92", unit: "g/L", range: "130-175", },
    { name: "C反应蛋白", value: "待复查", unit: "mg/L", range: "0-10", },
  ]
  let r = @labguard.analyze(items)
  assert_eq(@labguard.item_arrow(r.items[0]), "↑")
  assert_eq(@labguard.item_arrow(r.items[1]), "")
  assert_eq(@labguard.item_arrow(r.items[2]), "↓")
  assert_eq(@labguard.item_arrow(r.items[3]), "?")
}

///|
test "report_to_json：items 含 arrow 字段（↑/↓/空/?）" {
  let items : Array[@labguard.LabItem] = [
    { name: "血钾", value: "6.8", unit: "mmol/L", range: "3.5-5.5", },
    { name: "血钠", value: "140", unit: "mmol/L", range: "137-147", },
    { name: "血红蛋白", value: "92", unit: "g/L", range: "130-175", },
    { name: "C反应蛋白", value: "待复查", unit: "mg/L", range: "0-10", },
  ]
  let j = @labguard.report_to_json(@labguard.analyze(items))
  assert_true(j.contains("\"arrow\": \"↑\""))
  assert_true(j.contains("\"arrow\": \"↓\""))
  assert_true(j.contains("\"arrow\": \"\""))
  assert_true(j.contains("\"arrow\": \"?\""))
}
