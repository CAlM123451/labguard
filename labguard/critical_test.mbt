// 危急值规则与单位换算测试。

///|
fn hit_of(item : @labguard.LabItem) -> String? {
  match @labguard.assess_critical(item).hit {
    Some(h) => Some(h.rule_id)
    None => None
  }
}

///|
fn verify_of(item : @labguard.LabItem) -> String? {
  @labguard.assess_critical(item).verify
}

///|
test "血钾危急值：低钾与高钾" {
  assert_eq(
    hit_of({ name: "血钾", value: "2.8", unit: "mmol/L", range: "3.5-5.5", }),
    Some("potassium"),
  )
  assert_eq(
    hit_of({ name: "血钾", value: "6.8", unit: "mmol/L", range: "3.5-5.5", }),
    Some("potassium"),
  )
  assert_eq(
    hit_of({ name: "血钾", value: "3.0", unit: "mmol/L", range: "3.5-5.5", }),
    None,
  )
  assert_eq(
    hit_of({ name: "血钾", value: "6.0", unit: "mmol/L", range: "3.5-5.5", }),
    None,
  )
}

///|
test "血钾的别名与排除项" {
  assert_eq(
    hit_of({ name: "K+", value: "2.5", unit: "mmol/L", range: "3.5-5.5", }),
    Some("potassium"),
  )
  assert_eq(
    hit_of({ name: "尿钾", value: "2.5", unit: "mmol/L", range: "", }),
    None,
  )
}

///|
test "血钠危急值" {
  assert_eq(
    hit_of({ name: "血钠", value: "115", unit: "mmol/L", range: "137-147", }),
    Some("sodium"),
  )
  assert_eq(
    hit_of({ name: "血钠", value: "165", unit: "mmol/L", range: "137-147", }),
    Some("sodium"),
  )
  assert_eq(
    hit_of({ name: "血钠", value: "130", unit: "mmol/L", range: "137-147", }),
    None,
  )
}

///|
test "血糖危急值" {
  assert_eq(
    hit_of({ name: "血糖", value: "2.5", unit: "mmol/L", range: "3.9-6.1", }),
    Some("glucose"),
  )
  assert_eq(
    hit_of({ name: "血糖", value: "25.0", unit: "mmol/L", range: "3.9-6.1", }),
    Some("glucose"),
  )
  assert_eq(
    hit_of({
      name: "葡萄糖",
      value: "22.2",
      unit: "mmol/L",
      range: "3.9-6.1",
    }),
    None,
  )
}

///|
test "肌钙蛋白I 按参考上限 5 倍判定" {
  assert_eq(
    hit_of({
      name: "肌钙蛋白I",
      value: "0.6",
      unit: "ng/mL",
      range: "0-0.04",
    }),
    Some("troponin"),
  )
  assert_eq(
    hit_of({
      name: "肌钙蛋白I",
      value: "0.1",
      unit: "ng/mL",
      range: "0-0.04",
    }),
    None,
  )
}

///|
test "肌钙蛋白I 缺参考上限时提示核实" {
  let v = verify_of({
    name: "肌钙蛋白I",
    value: "0.6",
    unit: "ng/mL",
    range: "",
  })
  assert_true(v is Some(_))
  assert_true(
    match v {
      Some(msg) => msg.contains("参考上限")
      None => false
    },
  )
}

///|
test "INR 危急值" {
  assert_eq(
    hit_of({ name: "INR", value: "3.6", unit: "", range: "0.8-1.2", }),
    Some("inr"),
  )
  assert_eq(
    hit_of({
      name: "国际标准化比值",
      value: "3.0",
      unit: "",
      range: "0.8-1.2",
    }),
    None,
  )
}

///|
test "血红蛋白危急值" {
  assert_eq(
    hit_of({ name: "血红蛋白", value: "55", unit: "g/L", range: "130-175", }),
    Some("hemoglobin"),
  )
  assert_eq(
    hit_of({ name: "血红蛋白", value: "60", unit: "g/L", range: "130-175", }),
    None,
  )
  // 糖化血红蛋白不按血红蛋白规则处理
  assert_eq(
    hit_of({
      name: "糖化血红蛋白",
      value: "7.5",
      unit: "%",
      range: "4-6",
    }),
    None,
  )
}

///|
test "血小板危急值" {
  assert_eq(
    hit_of({
      name: "血小板",
      value: "25",
      unit: "×10⁹/L",
      range: "100-300",
    }),
    Some("platelet"),
  )
  assert_eq(
    hit_of({ name: "PLT", value: "30", unit: "×10⁹/L", range: "100-300", }),
    None,
  )
}

///|
test "肌酐危急值" {
  assert_eq(
    hit_of({ name: "肌酐", value: "850", unit: "μmol/L", range: "57-111", }),
    Some("creatinine"),
  )
  assert_eq(
    hit_of({ name: "肌酐", value: "707", unit: "μmol/L", range: "57-111", }),
    None,
  )
  // 肌酐清除率不按肌酐规则处理
  assert_eq(
    hit_of({ name: "肌酐清除率", value: "850", unit: "mL/min", range: "", }),
    None,
  )
}

///|
test "单位换算：mg/dL 到 mmol/L" {
  // 血糖 500 mg/dL ≈ 27.75 mmol/L → 高血糖危急值
  assert_eq(
    hit_of({ name: "血糖", value: "500", unit: "mg/dL", range: "70-99", }),
    Some("glucose"),
  )
  // 血糖 50 mg/dL ≈ 2.78 mmol/L → 低于 2.8 危急值
  assert_eq(
    hit_of({ name: "血糖", value: "50", unit: "mg/dL", range: "70-99", }),
    Some("glucose"),
  )
  // 血钾 30 mg/dL ≈ 7.67 mmol/L
  assert_eq(
    hit_of({ name: "血钾", value: "30", unit: "mg/dL", range: "3.5-5.5", }),
    Some("potassium"),
  )
  // 肌酐 10 mg/dL = 884 μmol/L
  assert_eq(
    hit_of({ name: "肌酐", value: "10", unit: "mg/dL", range: "57-111", }),
    Some("creatinine"),
  )
  // 血红蛋白 5 g/dL = 50 g/L
  assert_eq(
    hit_of({ name: "血红蛋白", value: "5", unit: "g/dL", range: "130-175", }),
    Some("hemoglobin"),
  )
  // 血小板 200 /uL → 0.2 ×10⁹/L
  assert_eq(
    hit_of({ name: "血小板", value: "200", unit: "/uL", range: "100-300", }),
    Some("platelet"),
  )
}

///|
test "单位换算后命中原因包含换算说明" {
  let r = @labguard.assess_critical({
    name: "血糖",
    value: "500",
    unit: "mg/dL",
    range: "70-99",
  })
  match r.hit {
    Some(h) => assert_true(h.reason.contains("换算为"))
    None => fail("应命中危急值")
  }
}

///|
test "单位不匹配时提示核实且不误报" {
  let r = @labguard.assess_critical({
    name: "血钾",
    value: "2.8",
    unit: "μg/L",
    range: "3.5-5.5",
  })
  assert_eq(r.hit, None)
  assert_true(r.verify is Some(_))
  assert_true(
    match r.verify {
      Some(msg) => msg.contains("不匹配")
      None => false
    },
  )
}

///|
test "未知项目与非法数值不误判" {
  let r1 = @labguard.assess_critical({
    name: "C反应蛋白",
    value: "200",
    unit: "mg/L",
    range: "0-10",
  })
  assert_eq(r1, { hit: None, verify: None, })
  let r2 = @labguard.assess_critical({
    name: "血钾",
    value: "--",
    unit: "mmol/L",
    range: "3.5-5.5",
  })
  assert_eq(r2, { hit: None, verify: None, })
}

///|
test "规则清单有 12 条" {
  assert_eq(@labguard.list_critical_rules().length(), 12)
}

///|
test "血钾危急值边界不外溢到相邻规则" {
  // 血钠 155 不危急（>160 才危急）
  assert_eq(
    hit_of({ name: "血钠", value: "155", unit: "mmol/L", range: "137-147", }),
    None,
  )
  // 血钾 5.9 不危急
  assert_eq(
    hit_of({ name: "血钾", value: "5.9", unit: "mmol/L", range: "3.5-5.5", }),
    None,
  )
}

///|
test "肌钙蛋白I 参考上限写法为 <0.04 时仍可判定" {
  assert_eq(
    hit_of({
      name: "肌钙蛋白I",
      value: "0.25",
      unit: "ng/mL",
      range: "<0.04",
    }),
    Some("troponin"),
  )
  assert_eq(
    hit_of({
      name: "肌钙蛋白I",
      value: "0.19",
      unit: "ng/mL",
      range: "<0.04",
    }),
    None,
  )
}

// ===== Issue #2：动脉血气（pH / PaCO2 / PaO2）与血钙 =====

///|
test "动脉血气 pH 危急值：低/高/边界/别名" {
  assert_eq(
    hit_of({ name: "pH", value: "7.10", unit: "", range: "7.35-7.45", }),
    Some("ph"),
  )
  assert_eq(
    hit_of({ name: "pH", value: "7.65", unit: "", range: "7.35-7.45", }),
    Some("ph"),
  )
  // 边界值 7.20 / 7.60 不判危急
  assert_eq(
    hit_of({ name: "pH", value: "7.20", unit: "", range: "7.35-7.45", }),
    None,
  )
  assert_eq(
    hit_of({ name: "pH", value: "7.60", unit: "", range: "7.35-7.45", }),
    None,
  )
  // 别名与中文名
  assert_eq(
    hit_of({ name: "酸碱度", value: "7.05", unit: "", range: "7.35-7.45", }),
    Some("ph"),
  )
  // 尿 pH 不按动脉血气判
  assert_eq(hit_of({ name: "尿pH", value: "5.0", unit: "", range: "", }), None)
}

///|
test "PaCO2 危急值：低/高/边界/kPa 换算" {
  assert_eq(
    hit_of({ name: "PaCO2", value: "15", unit: "mmHg", range: "35-45", }),
    Some("paco2"),
  )
  assert_eq(
    hit_of({ name: "PaCO2", value: "80", unit: "mmHg", range: "35-45", }),
    Some("paco2"),
  )
  assert_eq(
    hit_of({ name: "PaCO2", value: "20", unit: "mmHg", range: "35-45", }),
    None,
  )
  assert_eq(
    hit_of({ name: "PaCO2", value: "70", unit: "mmHg", range: "35-45", }),
    None,
  )
  // 7.5 kPa ≈ 56.3 mmHg → 不危急；10 kPa ≈ 75 mmHg → 危急（换算后）
  assert_eq(
    hit_of({ name: "PaCO2", value: "7.5", unit: "kPa", range: "35-45", }),
    None,
  )
  assert_eq(
    hit_of({ name: "PaCO2", value: "10", unit: "kPa", range: "35-45", }),
    Some("paco2"),
  )
  // 呼末二氧化碳不按 PaCO2 判
  assert_eq(
    hit_of({ name: "EtCO2", value: "10", unit: "mmHg", range: "35-45", }),
    None,
  )
}

///|
test "PaO2 危急值：低/边界/别名" {
  assert_eq(
    hit_of({ name: "PaO2", value: "35", unit: "mmHg", range: "80-100", }),
    Some("pao2"),
  )
  assert_eq(
    hit_of({ name: "PaO2", value: "40", unit: "mmHg", range: "80-100", }),
    None,
  )
  assert_eq(
    hit_of({ name: "氧分压", value: "30", unit: "mmHg", range: "80-100", }),
    Some("pao2"),
  )
}

///|
test "血钙危急值：低/高/边界/mg/dL 换算/排除项" {
  assert_eq(
    hit_of({ name: "血钙", value: "1.2", unit: "mmol/L", range: "2.11-2.52", }),
    Some("calcium"),
  )
  assert_eq(
    hit_of({ name: "血钙", value: "4.0", unit: "mmol/L", range: "2.11-2.52", }),
    Some("calcium"),
  )
  assert_eq(
    hit_of({ name: "血钙", value: "1.5", unit: "mmol/L", range: "2.11-2.52", }),
    None,
  )
  assert_eq(
    hit_of({ name: "血钙", value: "3.5", unit: "mmol/L", range: "2.11-2.52", }),
    None,
  )
  // 6.0 mg/dL = 1.497 mmol/L < 1.5 → 换算后命中；14.0 mg/dL = 3.493 → 不命中
  assert_eq(
    hit_of({ name: "血钙", value: "6.0", unit: "mg/dL", range: "2.11-2.52", }),
    Some("calcium"),
  )
  assert_eq(
    hit_of({ name: "血钙", value: "14.0", unit: "mg/dL", range: "2.11-2.52", }),
    None,
  )
  // 别名 Ca2+
  assert_eq(
    hit_of({ name: "Ca2+", value: "1.1", unit: "mmol/L", range: "2.11-2.52", }),
    Some("calcium"),
  )
  // 尿钙、游离钙不按总血钙判
  assert_eq(
    hit_of({ name: "尿钙", value: "1.0", unit: "mmol/L", range: "", }),
    None,
  )
  assert_eq(
    hit_of({ name: "游离钙", value: "1.0", unit: "mmol/L", range: "", }),
    None,
  )
}

///|
test "新规则单位不匹配时要核实而不误报" {
  // 血钙用 g/dL 无法换算 → verify 提示，且不命中
  let r = @labguard.assess_critical({
    name: "血钙",
    value: "1.2",
    unit: "g/dL",
    range: "2.11-2.52",
  })
  assert_eq(r.hit, None)
  assert_true(r.verify is Some(_))
  // PaCO2 用 mmol/L 无法换算 → verify
  let r2 = @labguard.assess_critical({
    name: "PaCO2",
    value: "15",
    unit: "mmol/L",
    range: "35-45",
  })
  assert_eq(r2.hit, None)
  assert_true(r2.verify is Some(_))
}
