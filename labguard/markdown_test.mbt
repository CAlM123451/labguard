// Markdown 报告输出测试。

///|
test "report_to_markdown 含表头与判定列" {
  let r = @labguard.analyze([
    @labguard.LabItem::{
      name: "血钾",
      value: "6.8",
      unit: "mmol/L",
      range: "3.5-5.5",
    },
    @labguard.LabItem::{
      name: "血钠",
      value: "140",
      unit: "mmol/L",
      range: "137-147",
    },
    @labguard.LabItem::{
      name: "C反应蛋白",
      value: "待复查",
      unit: "mg/L",
      range: "0-10",
    },
  ])
  let md = @labguard.report_to_markdown(r)
  assert_true(md.contains("# 检验结果判定报告"))
  assert_true(
    md.contains("| 项目 | 结果 | 单位 | 参考范围 | 判定 |"),
  )
  assert_true(md.contains("| --- | --- | --- | --- | --- |"))
  assert_true(md.contains("| 血钾 | 6.8 | mmol/L | 3.5-5.5 | 高↑ |"))
  assert_true(md.contains("| 血钠 | 140 | mmol/L | 137-147 | 正常 |"))
  assert_true(
    md.contains("| C反应蛋白 | 待复查 | mg/L | 0-10 | 无法判定 |"),
  )
}

///|
test "report_to_markdown 含危急值与需核实小节" {
  let r = @labguard.analyze([
    @labguard.LabItem::{
      name: "血钾",
      value: "2.5",
      unit: "mmol/L",
      range: "3.5-5.5",
    },
    @labguard.LabItem::{
      name: "血钾",
      value: "2.5",
      unit: "g/dL",
      range: "3.5-5.5",
    },
    @labguard.LabItem::{
      name: "肌钙蛋白I",
      value: "0.6",
      unit: "ng/mL",
      range: "",
    },
  ])
  let md = @labguard.report_to_markdown(r)
  assert_true(md.contains("## 危急值（1）"))
  assert_true(
    md.contains("- **血钾**：血钾 2.5 mmol/L —— 低于 3.0 mmol/L"),
  )
  assert_true(md.contains("## 需核实（2）"))
  assert_true(
    md.contains(
      "- 单位「g/dL」与血钾不匹配，请核实后判定危急值",
    ),
  )
  assert_true(md.contains("- 肌钙蛋白I 缺少可解析的参考上限"))
}

///|
test "report_to_markdown 无危急值时不出现该小节" {
  let r = @labguard.analyze([
    @labguard.LabItem::{
      name: "血钠",
      value: "140",
      unit: "mmol/L",
      range: "137-147",
    },
  ])
  let md = @labguard.report_to_markdown(r)
  assert_true(md.contains("| 血钠 | 140 | mmol/L | 137-147 | 正常 |"))
  assert_false(md.contains("## 危急值"))
  assert_false(md.contains("## 需核实"))
}

///|
test "report_to_markdown 空输入只有标题与汇总" {
  let md = @labguard.report_to_markdown(@labguard.analyze([]))
  assert_true(md.contains("# 检验结果判定报告"))
  assert_true(md.contains("共 0 项"))
  assert_false(md.contains("## 危急值"))
}

///|
test "report_to_markdown：含 CPS 段（血钾 5.9）" {
  let items : Array[@labguard.LabItem] = [
    { name: "血钾", value: "5.9", unit: "mmol/L", range: "3.5-5.3", },
  ]
  let md = @labguard.report_to_markdown(@labguard.analyze(items))
  assert_true(md.contains("## 危急值临近（CPS"))
}
