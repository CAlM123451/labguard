// CDL 测试：血糖、HbA1c、尿酸、LDL 的阈值判定。

///|
test "assess_cdl：血糖 7.0 → 糖尿病；5.6–6.9 → IFG；<5.6 → None" {
  match @labguard.assess_cdl("空腹血糖", 7.0, "mmol/L") {
    Some(h) => assert_eq(h.rule_id, "cdl_glucose_dm")
    None => fail("应命中 CDL")
  }
  match @labguard.assess_cdl("血糖", 6.0, "mmol/L") {
    Some(h) => assert_eq(h.rule_id, "cdl_glucose_ifg")
    None => fail("应命中 IFG")
  }
  assert_true(@labguard.assess_cdl("血糖", 5.0, "mmol/L") is None)
  // 单位不是 mmol/L → None
  assert_true(@labguard.assess_cdl("血糖", 200.0, "mg/dL") is None)
}

///|
test "assess_cdl：HbA1c ≥6.5 → 糖尿病；<6.5 → None" {
  match @labguard.assess_cdl("糖化血红蛋白", 6.5, "%") {
    Some(h) => assert_eq(h.rule_id, "cdl_hba1c_dm")
    None => fail("应命中")
  }
  match @labguard.assess_cdl("HbA1c", 6.4, "%") {
    Some(_) => fail("不应命中")
    None => ()
  }
  assert_true(@labguard.assess_cdl("糖化血红蛋白", 7.0, "mmol/L") is None)
}

///|
test "assess_cdl：尿酸 >420 → 高尿酸血症；≤420 → None；尿尿酸 不命中" {
  match @labguard.assess_cdl("尿酸", 500.0, "μmol/L") {
    Some(h) => assert_eq(h.rule_id, "cdl_urate_gout")
    None => fail("应命中")
  }
  match @labguard.assess_cdl("血尿酸", 420.0, "μmol/L") {
    Some(_) => fail("420 不应命中（>420 才命中）")
    None => ()
  }
  assert_true(@labguard.assess_cdl("尿尿酸", 500.0, "μmol/L") is None)
}

///|
test "assess_cdl：LDL ≥3.4 → 升高；<3.4 → None" {
  match @labguard.assess_cdl("LDL-C", 3.4, "mmol/L") {
    Some(h) => assert_eq(h.rule_id, "cdl_ldl_high")
    None => fail("应命中")
  }
  match @labguard.assess_cdl("低密度脂蛋白", 3.0, "mmol/L") {
    Some(_) => fail("不应命中")
    None => ()
  }
}

///|
test "assess_cdl：未知项目 → None；list_cdl_rules 有 5 条" {
  assert_true(@labguard.assess_cdl("血钾", 6.8, "mmol/L") is None)
  assert_true(@labguard.assess_cdl("血清钠", 140.0, "mmol/L") is None)
  assert_eq(@labguard.list_cdl_rules().length(), 5)
}

///|
test "全角归一化覆盖 analyte_key / cvi_of / cdl_key（2026-12-30 第一遍审查补）" {
  // 参考区间查询：全角 ＡＬＴ / Ｃ反应蛋白 应能归一化
  assert_eq(@labguard.analyte_key("ＡＬＴ"), "alt")
  assert_eq(@labguard.analyte_key("Ｃ反应蛋白"), "crp")
  // CVi 查询：全角 ＡＬＴ / 血钾 应能查到
  assert_eq(@labguard.cvi_of("ＡＬＴ"), Some(15.3))
  assert_eq(@labguard.cvi_of("血钾"), Some(4.8))
  assert_eq(@labguard.cvi_of("ＡＬＴ"), @labguard.cvi_of("alt"))
  // CDL 判定：全角名称/全角单位也能命中
  match @labguard.assess_cdl("空腹血糖", 7.2, "ｍｍｏｌ／Ｌ") {
    Some(h) => assert_eq(h.rule_id, "cdl_glucose_dm")
    None => fail("全角单位应能判定 CDL")
  }
  match @labguard.assess_cdl("ＬＤＬ", 3.5, "mmol/L") {
    Some(h) => assert_eq(h.rule_id, "cdl_ldl_high")
    None => fail("全角名称应能判定 CDL")
  }
}
