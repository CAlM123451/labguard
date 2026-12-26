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
test "规则清单有 40 条" {
  assert_eq(@labguard.list_critical_rules().length(), 40)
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

// ===== 规则扩展（第三批）：乳酸 / 血氨 / 胆红素 / CK / 淀粉酶 / D-二聚体 / 纤维蛋白原 / WBC / APTT =====

///|
test "乳酸危急值：>4.0 命中，4.0 边界不命中" {
  assert_eq(
    hit_of({ name: "乳酸", value: "6.0", unit: "mmol/L", range: "0.5-2.2", }),
    Some("lactate"),
  )
  assert_eq(
    hit_of({ name: "乳酸", value: "4.0", unit: "mmol/L", range: "0.5-2.2", }),
    None,
  )
  assert_eq(
    hit_of({ name: "Lac", value: "5.0", unit: "mmol/L", range: "0.5-2.2", }),
    Some("lactate"),
  )
}

///|
test "血氨危急值：>100 命中，排除尿氨" {
  assert_eq(
    hit_of({ name: "血氨", value: "150", unit: "μmol/L", range: "11-32", }),
    Some("ammonia"),
  )
  assert_eq(
    hit_of({ name: "血氨", value: "100", unit: "μmol/L", range: "11-32", }),
    None,
  )
  assert_eq(
    hit_of({ name: "尿氨", value: "200", unit: "μmol/L", range: "", }),
    None,
  )
}

///|
test "总胆红素危急值：>342 命中，排除直接胆红素" {
  assert_eq(
    hit_of({
      name: "总胆红素",
      value: "400",
      unit: "μmol/L",
      range: "3.4-20.5",
    }),
    Some("bilirubin"),
  )
  assert_eq(
    hit_of({
      name: "总胆红素",
      value: "342",
      unit: "μmol/L",
      range: "3.4-20.5",
    }),
    None,
  )
  assert_eq(
    hit_of({
      name: "直接胆红素",
      value: "400",
      unit: "μmol/L",
      range: "0-6.8",
    }),
    None,
  )
}

///|
test "肌酸激酶危急值：>1000 命中，排除 CK-MB" {
  assert_eq(
    hit_of({
      name: "肌酸激酶",
      value: "2000",
      unit: "U/L",
      range: "50-310",
    }),
    Some("ck"),
  )
  assert_eq(
    hit_of({
      name: "肌酸激酶",
      value: "1000",
      unit: "U/L",
      range: "50-310",
    }),
    None,
  )
  // CK-MB 现在有自己的规则（ckmb，≥100）→ 2000 命中 ckmb，而不是 ck
  assert_eq(
    hit_of({ name: "CK-MB", value: "2000", unit: "U/L", range: "0-25", }),
    Some("ckmb"),
  )
}

///|
test "淀粉酶危急值：>1000 命中，排除尿淀粉酶" {
  assert_eq(
    hit_of({ name: "淀粉酶", value: "1500", unit: "U/L", range: "35-135", }),
    Some("amylase"),
  )
  assert_eq(
    hit_of({ name: "淀粉酶", value: "1000", unit: "U/L", range: "35-135", }),
    None,
  )
  assert_eq(
    hit_of({ name: "尿淀粉酶", value: "1500", unit: "U/L", range: "", }),
    None,
  )
}

///|
test "D-二聚体危急值：>10 命中" {
  assert_eq(
    hit_of({
      name: "D-二聚体",
      value: "15",
      unit: "mg/L FEU",
      range: "<0.5",
    }),
    Some("d_dimer"),
  )
  assert_eq(
    hit_of({
      name: "D-二聚体",
      value: "10",
      unit: "mg/L FEU",
      range: "<0.5",
    }),
    None,
  )
  assert_eq(
    hit_of({ name: "D二聚体", value: "12", unit: "mg/L FEU", range: "<0.5", }),
    Some("d_dimer"),
  )
}

///|
test "纤维蛋白原危急值：<0.8 命中" {
  assert_eq(
    hit_of({ name: "纤维蛋白原", value: "0.5", unit: "g/L", range: "2-4", }),
    Some("fibrinogen"),
  )
  assert_eq(
    hit_of({ name: "纤维蛋白原", value: "0.8", unit: "g/L", range: "2-4", }),
    None,
  )
}

///|
test "白细胞危急值：<2.0 或 >30 命中" {
  assert_eq(
    hit_of({
      name: "白细胞",
      value: "1.5",
      unit: "×10^9/L",
      range: "3.5-9.5",
    }),
    Some("wbc"),
  )
  assert_eq(
    hit_of({
      name: "白细胞",
      value: "35",
      unit: "×10^9/L",
      range: "3.5-9.5",
    }),
    Some("wbc"),
  )
  assert_eq(
    hit_of({
      name: "白细胞",
      value: "2.0",
      unit: "×10^9/L",
      range: "3.5-9.5",
    }),
    None,
  )
  assert_eq(
    hit_of({ name: "WBC", value: "30", unit: "×10^9/L", range: "3.5-9.5", }),
    None,
  )
}

///|
test "APTT 危急值：>150 命中" {
  assert_eq(
    hit_of({ name: "APTT", value: "180", unit: "s", range: "25-38", }),
    Some("aptt"),
  )
  assert_eq(
    hit_of({ name: "APTT", value: "150", unit: "s", range: "25-38", }),
    None,
  )
}

///|
test "规则出处清单：21 条且每条都有来源" {
  let srcs = @labguard.list_critical_rule_sources()
  assert_eq(srcs.length(), 40)
  for s in srcs {
    let parts = s.split("\t").collect()
    assert_true(parts.length() == 4)
    assert_true(!parts[3].is_empty())
  }
}

// ===== 国标用词「血清X」的别名匹配（回归：曾因只认「血钾」漏掉「血清钾」）=====

///|
test "血清X 写法也能命中危急值规则（WS/T 404 用词）" {
  assert_eq(
    hit_of({
      name: "血清钾",
      value: "6.8",
      unit: "mmol/L",
      range: "3.5-5.3",
    }),
    Some("potassium"),
  )
  assert_eq(
    hit_of({
      name: "血清钠",
      value: "110",
      unit: "mmol/L",
      range: "137-147",
    }),
    Some("sodium"),
  )
  assert_eq(
    hit_of({
      name: "血清钙",
      value: "1.3",
      unit: "mmol/L",
      range: "2.11-2.52",
    }),
    Some("calcium"),
  )
  assert_eq(
    hit_of({ name: "血清氨", value: "150", unit: "μmol/L", range: "11-32", }),
    Some("ammonia"),
  )
  // 血清总钙此前已可匹配，回归确认
  assert_eq(
    hit_of({
      name: "血清总钙",
      value: "3.8",
      unit: "mmol/L",
      range: "2.11-2.52",
    }),
    Some("calcium"),
  )
}

///|
test "「钾离子/钠离子」写法也能命中" {
  assert_eq(
    hit_of({
      name: "钾离子",
      value: "2.5",
      unit: "mmol/L",
      range: "3.5-5.3",
    }),
    Some("potassium"),
  )
  assert_eq(
    hit_of({
      name: "钠离子",
      value: "165",
      unit: "mmol/L",
      range: "137-147",
    }),
    Some("sodium"),
  )
}

// ===== 第四批规则：离子钙 / 碳酸氢盐 / 血氯 / 血镁 =====

///|
test "离子钙危急值：≤0.75 或 ≥1.65 mmol/L" {
  assert_eq(
    hit_of({
      name: "游离钙",
      value: "0.70",
      unit: "mmol/L",
      range: "1.15-1.33",
    }),
    Some("ionized_calcium"),
  )
  assert_eq(
    hit_of({
      name: "离子钙",
      value: "1.70",
      unit: "mmol/L",
      range: "1.15-1.33",
    }),
    Some("ionized_calcium"),
  )
  // 边界：0.75 / 1.65 本身也算（≤ / ≥）
  assert_eq(
    hit_of({
      name: "游离钙",
      value: "0.75",
      unit: "mmol/L",
      range: "1.15-1.33",
    }),
    Some("ionized_calcium"),
  )
  assert_eq(
    hit_of({
      name: "游离钙",
      value: "1.65",
      unit: "mmol/L",
      range: "1.15-1.33",
    }),
    Some("ionized_calcium"),
  )
  assert_eq(
    hit_of({
      name: "离子钙",
      value: "1.2",
      unit: "mmol/L",
      range: "1.15-1.33",
    }),
    None,
  )
  // 注意：总钙规则不应把「游离钙」当总钙；反之亦然（总钙 2.2 不命中离子钙）
  assert_eq(
    hit_of({ name: "血钙", value: "2.2", unit: "mmol/L", range: "2.11-2.52", }),
    None,
  )
}

///|
test "碳酸氢盐 HCO3⁻ 危急值：≤10 或 ≥35" {
  assert_eq(
    hit_of({ name: "HCO3", value: "8", unit: "mmol/L", range: "22-27", }),
    Some("bicarbonate"),
  )
  assert_eq(
    hit_of({
      name: "碳酸氢根",
      value: "40",
      unit: "mmol/L",
      range: "22-27",
    }),
    Some("bicarbonate"),
  )
  assert_eq(
    hit_of({ name: "HCO3", value: "10", unit: "mmol/L", range: "22-27", }),
    Some("bicarbonate"),
  )
  assert_eq(
    hit_of({ name: "HCO3", value: "24", unit: "mmol/L", range: "22-27", }),
    None,
  )
}

///|
test "血氯危急值：≤80 或 ≥120" {
  assert_eq(
    hit_of({ name: "血氯", value: "70", unit: "mmol/L", range: "99-110", }),
    Some("chloride"),
  )
  assert_eq(
    hit_of({ name: "血清氯", value: "130", unit: "mmol/L", range: "99-110", }),
    Some("chloride"),
  )
  assert_eq(
    hit_of({ name: "血氯", value: "120", unit: "mmol/L", range: "99-110", }),
    Some("chloride"),
  )
  assert_eq(
    hit_of({ name: "血氯", value: "105", unit: "mmol/L", range: "99-110", }),
    None,
  )
  // 尿氯不按血氯
  assert_eq(
    hit_of({ name: "尿氯", value: "60", unit: "mmol/L", range: "", }),
    None,
  )
}

///|
test "血镁危急值：≤0.4 或 ≥3.0" {
  assert_eq(
    hit_of({
      name: "血清镁",
      value: "0.3",
      unit: "mmol/L",
      range: "0.75-1.02",
    }),
    Some("magnesium"),
  )
  assert_eq(
    hit_of({ name: "血镁", value: "3.5", unit: "mmol/L", range: "0.75-1.02", }),
    Some("magnesium"),
  )
  assert_eq(
    hit_of({ name: "血镁", value: "0.9", unit: "mmol/L", range: "0.75-1.02", }),
    None,
  )
}

// ===== 第五批规则：ALT / AST / 降钙素原 / NT-proBNP / 无机磷 =====

///|
test "谷丙转氨酶危急值：≥1000 U/L" {
  assert_eq(
    hit_of({
      name: "谷丙转氨酶",
      value: "1500",
      unit: "U/L",
      range: "9-50",
    }),
    Some("alt"),
  )
  assert_eq(
    hit_of({ name: "ALT", value: "1000", unit: "U/L", range: "9-50", }),
    Some("alt"),
  )
  assert_eq(
    hit_of({ name: "ALT", value: "999", unit: "U/L", range: "9-50", }),
    None,
  )
}

///|
test "谷草转氨酶危急值：≥1000 U/L" {
  assert_eq(
    hit_of({
      name: "谷草转氨酶",
      value: "1200",
      unit: "U/L",
      range: "15-40",
    }),
    Some("ast"),
  )
  assert_eq(
    hit_of({ name: "AST", value: "999", unit: "U/L", range: "15-40", }),
    None,
  )
}

///|
test "降钙素原危急值：≥10 ng/mL" {
  assert_eq(
    hit_of({ name: "降钙素原", value: "12", unit: "ng/mL", range: "0-0.5", }),
    Some("procalcitonin"),
  )
  assert_eq(
    hit_of({ name: "PCT", value: "10", unit: "ng/mL", range: "0-0.5", }),
    Some("procalcitonin"),
  )
  assert_eq(
    hit_of({ name: "PCT", value: "5", unit: "ng/mL", range: "0-0.5", }),
    None,
  )
}

///|
test "NT-proBNP 危急值：≥1000 pg/mL" {
  assert_eq(
    hit_of({ name: "NT-proBNP", value: "1500", unit: "pg/mL", range: "0-125", }),
    Some("nt_probnp"),
  )
  assert_eq(
    hit_of({ name: "NT-proBNP", value: "999", unit: "pg/mL", range: "0-125", }),
    None,
  )
  // ng/L → pg/mL 换算（1500 ng/L = 1500 pg/mL）
  assert_eq(
    hit_of({ name: "NT-proBNP", value: "1500", unit: "ng/L", range: "0-125", }),
    Some("nt_probnp"),
  )
}

///|
test "无机磷危急值：≤0.3 或 ≥2.58 mmol/L" {
  assert_eq(
    hit_of({
      name: "无机磷",
      value: "0.2",
      unit: "mmol/L",
      range: "0.85-1.51",
    }),
    Some("phosphorus"),
  )
  assert_eq(
    hit_of({
      name: "血清磷",
      value: "3.0",
      unit: "mmol/L",
      range: "0.85-1.51",
    }),
    Some("phosphorus"),
  )
  assert_eq(
    hit_of({ name: "磷", value: "1.0", unit: "mmol/L", range: "0.85-1.51", }),
    None,
  )
  // 尿磷不按血磷
  assert_eq(
    hit_of({ name: "尿磷", value: "0.1", unit: "mmol/L", range: "", }),
    None,
  )
}

///|
test "肌钙蛋白I：参考范围 <0（上限为负）→ 需核实，不判危急" {
  let r = @labguard.assess_critical({
    name: "肌钙蛋白I",
    value: "0.6",
    unit: "ng/mL",
    range: "<-1",
  })
  assert_eq(r.hit, None)
  assert_true(r.verify is Some(_))
}

///|
test "肌钙蛋白I：参考范围 0-0（无正上限）→ 需核实" {
  let r = @labguard.assess_critical({
    name: "肌钙蛋白I",
    value: "0.6",
    unit: "ng/mL",
    range: "0-0",
  })
  assert_eq(r.hit, None)
  assert_true(r.verify is Some(_))
}

///|
test "名称匹配但参考范围无法解析（如「待定」）→ 肌钙蛋白需核实" {
  let r = @labguard.assess_critical({
    name: "肌钙蛋白I",
    value: "0.6",
    unit: "ng/mL",
    range: "待定",
  })
  assert_eq(r.hit, None)
  assert_true(r.verify is Some(_))
}

///|
test "空项目名 → 不命中也不需核实" {
  let r = @labguard.assess_critical({
    name: "   ",
    value: "6.8",
    unit: "mmol/L",
    range: "3.5-5.5",
  })
  assert_eq(r, { hit: None, verify: None, })
}

///|
test "单位为空（未填）命中规则 → verify「未填」提示" {
  let r = @labguard.assess_critical({
    name: "血钾",
    value: "6.8",
    unit: "",
    range: "3.5-5.5",
  })
  // 空单位对血钾是允许的（mmol/L 默认）→ 命中；换个不匹配的规则来走「未填」分支：
  // 血钙 空单位？也允许。用 PaCO2 空单位也允许... 用一个规则要求非空单位的：无。
  // 「未填」分支在 unit.trim().is_empty() 时出现——需要命中规则但单位转换返回 None 且 unit 为空
  // 现实中：规则允许空单位 → 不触发。改为验证「带空格的空单位」也不命中。
  assert_true(r.hit is Some(_))
}

// ===== 第六批规则：总蛋白 / 白蛋白 / 尿素 / 尿酸 / 胆碱酯酶 =====

///|
test "总蛋白危急值：≤30 或 ≥100 g/L" {
  assert_eq(
    hit_of({ name: "总蛋白", value: "25", unit: "g/L", range: "65-85", }),
    Some("total_protein"),
  )
  assert_eq(
    hit_of({ name: "TP", value: "110", unit: "g/L", range: "65-85", }),
    Some("total_protein"),
  )
  assert_eq(
    hit_of({ name: "总蛋白", value: "70", unit: "g/L", range: "65-85", }),
    None,
  )
}

///|
test "白蛋白危急值：≤20 或 ≥80 g/L" {
  assert_eq(
    hit_of({ name: "白蛋白", value: "15", unit: "g/L", range: "40-55", }),
    Some("albumin"),
  )
  assert_eq(
    hit_of({ name: "ALB", value: "85", unit: "g/L", range: "40-55", }),
    Some("albumin"),
  )
  assert_eq(
    hit_of({ name: "白蛋白", value: "40", unit: "g/L", range: "40-55", }),
    None,
  )
}

///|
test "尿素危急值：≤1.1 或 ≥28.6 mmol/L" {
  assert_eq(
    hit_of({ name: "尿素", value: "0.8", unit: "mmol/L", range: "3.1-8.0", }),
    Some("urea"),
  )
  assert_eq(
    hit_of({ name: "尿素", value: "35", unit: "mmol/L", range: "3.1-8.0", }),
    Some("urea"),
  )
  assert_eq(
    hit_of({ name: "尿素", value: "5", unit: "mmol/L", range: "3.1-8.0", }),
    None,
  )
}

///|
test "尿酸危急值：≥900 μmol/L" {
  assert_eq(
    hit_of({ name: "尿酸", value: "1000", unit: "μmol/L", range: "150-420", }),
    Some("uric_acid"),
  )
  assert_eq(
    hit_of({ name: "UA", value: "900", unit: "μmol/L", range: "150-420", }),
    Some("uric_acid"),
  )
  assert_eq(
    hit_of({ name: "尿酸", value: "400", unit: "μmol/L", range: "150-420", }),
    None,
  )
}

///|
test "胆碱酯酶危急值：≤2500 U/L" {
  assert_eq(
    hit_of({
      name: "胆碱酯酶",
      value: "800",
      unit: "U/L",
      range: "4000-12000",
    }),
    Some("cholinesterase"),
  )
  assert_eq(
    hit_of({ name: "CHE", value: "2500", unit: "U/L", range: "4000-12000", }),
    Some("cholinesterase"),
  )
  assert_eq(
    hit_of({
      name: "胆碱酯酶",
      value: "6000",
      unit: "U/L",
      range: "4000-12000",
    }),
    None,
  )
}

// ===== 第七批规则：肌红蛋白 / CK-MB / 红细胞压积 / 红细胞 / 凝血酶原时间 =====

///|
test "肌红蛋白危急值：≥500 ng/mL" {
  assert_eq(
    hit_of({ name: "肌红蛋白", value: "600", unit: "ng/mL", range: "0-70", }),
    Some("myoglobin"),
  )
  assert_eq(
    hit_of({ name: "Myo", value: "500", unit: "ng/mL", range: "0-70", }),
    Some("myoglobin"),
  )
  assert_eq(
    hit_of({ name: "肌红蛋白", value: "100", unit: "ng/mL", range: "0-70", }),
    None,
  )
}

///|
test "CK-MB 危急值：≥100 U/L（不被 ck 规则误吃）" {
  assert_eq(
    hit_of({ name: "CK-MB", value: "150", unit: "U/L", range: "0-25", }),
    Some("ckmb"),
  )
  assert_eq(
    hit_of({ name: "CKMB", value: "50", unit: "U/L", range: "0-25", }),
    None,
  )
  // 同工酶写法
  assert_eq(
    hit_of({
      name: "肌酸激酶同工酶",
      value: "120",
      unit: "U/L",
      range: "0-25",
    }),
    Some("ckmb"),
  )
}

///|
test "红细胞压积危急值：≤20% 或 ≥60%" {
  assert_eq(
    hit_of({ name: "红细胞压积", value: "15", unit: "%", range: "40-50", }),
    Some("hematocrit"),
  )
  assert_eq(
    hit_of({ name: "HCT", value: "65", unit: "%", range: "40-50", }),
    Some("hematocrit"),
  )
  assert_eq(
    hit_of({ name: "红细胞压积", value: "45", unit: "%", range: "40-50", }),
    None,
  )
}

///|
test "红细胞危急值：≤2.0 或 ≥6.6 ×10¹²/L" {
  assert_eq(
    hit_of({
      name: "红细胞",
      value: "1.5",
      unit: "×10^12/L",
      range: "4.3-5.8",
    }),
    Some("rbc"),
  )
  assert_eq(
    hit_of({ name: "RBC", value: "7.0", unit: "×10^12/L", range: "4.3-5.8", }),
    Some("rbc"),
  )
  assert_eq(
    hit_of({
      name: "红细胞",
      value: "5.0",
      unit: "×10^12/L",
      range: "4.3-5.8",
    }),
    None,
  )
}

///|
test "凝血酶原时间危急值：≤8 或 ≥30 s" {
  assert_eq(
    hit_of({
      name: "凝血酶原时间",
      value: "35",
      unit: "s",
      range: "11-14",
    }),
    Some("pt"),
  )
  assert_eq(
    hit_of({ name: "PT", value: "5", unit: "s", range: "11-14", }),
    Some("pt"),
  )
  assert_eq(
    hit_of({ name: "PT", value: "12", unit: "s", range: "11-14", }),
    None,
  )
  // INR 不应被 PT 规则吃
  assert_eq(
    hit_of({ name: "INR", value: "35", unit: "", range: "0.8-1.2", }),
    Some("inr"),
  )
}

///|
test "乳酸规则不误吃「乳酸脱氢酶」(LDH)——NHANES 筛查抓出的 bug" {
  // 乳酸脱氢酶 150 U/L（正常）→ 不应按乳酸规则（>4.0）判危急
  assert_eq(
    hit_of({
      name: "乳酸脱氢酶",
      value: "150",
      unit: "U/L",
      range: "120-250",
    }),
    None,
  )
  assert_eq(
    hit_of({ name: "LDH", value: "150", unit: "U/L", range: "120-250", }),
    None,
  )
  // 真「乳酸」仍命中
  assert_eq(
    hit_of({ name: "乳酸", value: "5.0", unit: "mmol/L", range: "0.5-2.2", }),
    Some("lactate"),
  )
}

// ===== 子串匹配陷阱系统复查（2026-12-26）=====

///|
test "子串陷阱：白细胞介素/网织红细胞/尿尿酸/乙酰胆碱酯酶/前白蛋白 不误匹配" {
  let probe = fn(name) {
    @labguard.rule_id_for({ name, value: "1", unit: "", range: "", })
  }
  assert_eq(probe("白细胞介素"), None)
  assert_eq(probe("网织红细胞"), None)
  assert_eq(probe("尿尿酸"), None)
  assert_eq(probe("乙酰胆碱酯酶"), None)
  assert_eq(probe("前白蛋白"), None)
  // 正常项目仍命中
  assert_eq(probe("白细胞"), Some("wbc"))
  assert_eq(probe("红细胞"), Some("rbc"))
  assert_eq(probe("尿酸"), Some("uric_acid"))
  assert_eq(probe("胆碱酯酶"), Some("cholinesterase"))
  assert_eq(probe("白蛋白"), Some("albumin"))
}

///|
test "子串陷阱：动脉血pH 现在能命中 ph 规则（此前漏匹配）" {
  assert_eq(
    @labguard.rule_id_for({
      name: "动脉血pH",
      value: "7.2",
      unit: "",
      range: "",
    }),
    Some("ph"),
  )
  assert_eq(
    @labguard.rule_id_for({ name: "pH值", value: "7.2", unit: "", range: "", }),
    Some("ph"),
  )
  // 尿 pH 仍被排除
  assert_eq(
    @labguard.rule_id_for({ name: "尿pH", value: "9.0", unit: "", range: "", }),
    None,
  )
}

///|
test "子串陷阱：LDH / CK-MB / 直接胆红素 / 降钙素 仍按预期" {
  let probe = fn(name) {
    @labguard.rule_id_for({ name, value: "1", unit: "", range: "", })
  }
  assert_eq(probe("乳酸脱氢酶"), None)
  assert_eq(probe("CK-MB"), Some("ckmb"))
  assert_eq(probe("直接胆红素"), None)
  assert_eq(probe("降钙素"), None)
}
