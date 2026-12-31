// 单位换算表逐规则测试：覆盖 convert_to_standard 的每个分支（含换算与不识别）。

///|
fn u_of(
  rule_id : String,
  value : Double,
  raw_unit : String,
) -> (Double, Bool, String)? {
  match @labguard.convert_to_standard(rule_id, value, raw_unit) {
    Some(n) => Some((n.value, n.converted, n.unit))
    None => None
  }
}

///|
test "units：血钾 mmol/L 与 mg/dL" {
  assert_eq(u_of("potassium", 4.0, "mmol/L"), Some((4.0, false, "mmol/L")))
  assert_eq(u_of("potassium", 4.0, "mmol/l"), Some((4.0, false, "mmol/L")))
  assert_eq(u_of("potassium", 4.0, ""), Some((4.0, false, "mmol/L")))
  // 3.91 mg/dL = 1 mmol/L → 39.1 mg/dL → 10
  match u_of("potassium", 39.1, "mg/dL") {
    Some((v, c, unit)) => {
      assert_true(c)
      assert_eq(unit, "mmol/L")
      assert_true(v > 9.9 && v < 10.1)
    }
    None => fail("mg/dL 应可换算")
  }
  assert_true(u_of("potassium", 4.0, "g/dL") is None)
}

///|
test "units：血钠 mmol/L 与 mg/dL" {
  assert_eq(u_of("sodium", 140.0, "mmol/L"), Some((140.0, false, "mmol/L")))
  match u_of("sodium", 322.0, "mg/dL") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 139.0 && v < 141.0)
    }
    None => fail("mg/dL 应可换算")
  }
  assert_true(u_of("sodium", 140.0, "g/L") is None)
}

///|
test "units：血糖 mmol/L、mg/dL、g/L" {
  assert_eq(u_of("glucose", 5.0, "mmol/L"), Some((5.0, false, "mmol/L")))
  match u_of("glucose", 180.0, "mg/dL") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 9.9 && v < 10.1)
    }
    None => fail("mg/dL 应可换算")
  }
  match u_of("glucose", 1.8, "g/L") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 9.9 && v < 10.1)
    }
    None => fail("g/L 应可换算")
  }
  assert_true(u_of("glucose", 5.0, "ng/mL") is None)
}

///|
test "units：肌钙蛋白 ng/mL、ng/L、mg/L" {
  assert_eq(u_of("troponin", 0.5, "ng/mL"), Some((0.5, false, "ng/mL")))
  match u_of("troponin", 500.0, "ng/L") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 0.49 && v < 0.51)
    }
    None => fail("ng/L 应可换算")
  }
  match u_of("troponin", 500.0, "pg/mL") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 0.49 && v < 0.51)
    }
    None => fail("pg/mL 应可换算")
  }
  match u_of("troponin", 0.001, "mg/L") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 0.99 && v < 1.01)
    }
    None => fail("mg/L 应可换算")
  }
  assert_true(u_of("troponin", 0.5, "mmol/L") is None)
}

///|
test "units：INR 各种写法" {
  assert_eq(u_of("inr", 1.0, ""), Some((1.0, false, "")))
  assert_eq(u_of("inr", 1.0, "INR"), Some((1.0, false, "")))
  assert_eq(u_of("inr", 1.0, "比值"), Some((1.0, false, "")))
  assert_eq(u_of("inr", 1.0, "ratio"), Some((1.0, false, "")))
  assert_eq(u_of("inr", 1.0, "PT-INR"), Some((1.0, false, "")))
  assert_true(u_of("inr", 1.0, "s") is None)
}

///|
test "units：血红蛋白 g/L、g/dL、mg/dL" {
  assert_eq(u_of("hemoglobin", 130.0, "g/L"), Some((130.0, false, "g/L")))
  match u_of("hemoglobin", 13.0, "g/dL") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 129.0 && v < 131.0)
    }
    None => fail("g/dL 应可换算")
  }
  match u_of("hemoglobin", 13000.0, "mg/dL") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 129.0 && v < 131.0)
    }
    None => fail("mg/dL 应可换算")
  }
  assert_true(u_of("hemoglobin", 130.0, "s") is None)
}

///|
test "units：血小板 ×10⁹/L 与 /uL" {
  assert_eq(
    u_of("platelet", 100.0, "×10⁹/L"),
    Some((100.0, false, "*10^9/L")),
  )
  assert_eq(u_of("platelet", 100.0, "x10^9/L"), Some((100.0, false, "*10^9/L")))
  assert_eq(u_of("platelet", 100.0, "10^9/l"), Some((100.0, false, "*10^9/L")))
  // 1,200 /uL → 1.2 ×10⁹/L
  match u_of("platelet", 1200.0, "/uL") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 1.19 && v < 1.21)
    }
    None => fail("/uL 应可换算")
  }
  // 20,000,000,000 /L = 20 ×10⁹/L；裸 /L 必须 ÷1e9，而不是 ÷1e3。
  assert_eq(
    u_of("platelet", 20000000000.0, "/L"),
    Some((20.0, true, "*10^9/L")),
  )
  assert_true(u_of("platelet", 100.0, "g/L") is None)
}

///|
test "units：肌酐 μmol/L、mg/dL、mmol/L" {
  assert_eq(u_of("creatinine", 80.0, "μmol/L"), Some((80.0, false, "umol/L")))
  match u_of("creatinine", 1.0, "mg/dL") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 88.0 && v < 89.0)
    }
    None => fail("mg/dL 应可换算")
  }
  match u_of("creatinine", 0.08, "mmol/L") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 79.0 && v < 81.0)
    }
    None => fail("mmol/L 应可换算")
  }
  assert_true(u_of("creatinine", 80.0, "mg/L") is None)
}

///|
test "units：pH 无量纲" {
  assert_eq(u_of("ph", 7.4, ""), Some((7.4, false, "")))
  assert_eq(u_of("ph", 7.4, "pH"), Some((7.4, false, "")))
  assert_eq(u_of("ph", 7.4, "酸碱度"), Some((7.4, false, "")))
  assert_true(u_of("ph", 7.4, "mmol/L") is None)
}

///|
test "units：PaCO2 / PaO2 mmHg 与 kPa" {
  assert_eq(u_of("paco2", 40.0, "mmHg"), Some((40.0, false, "mmHg")))
  match u_of("paco2", 5.3, "kPa") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 39.5 && v < 40.5)
    }
    None => fail("kPa 应可换算")
  }
  assert_true(u_of("paco2", 40.0, "mmol/L") is None)
  assert_eq(u_of("pao2", 90.0, "mmHg"), Some((90.0, false, "mmHg")))
  match u_of("pao2", 10.0, "kPa") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 74.0 && v < 76.0)
    }
    None => fail("kPa 应可换算")
  }
}

///|
test "units：血钙 mmol/L、mg/dL、mEq/L" {
  assert_eq(u_of("calcium", 2.3, "mmol/L"), Some((2.3, false, "mmol/L")))
  match u_of("calcium", 8.0, "mg/dL") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 1.99 && v < 2.01)
    }
    None => fail("mg/dL 应可换算")
  }
  match u_of("calcium", 4.6, "mEq/L") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 2.29 && v < 2.31)
    }
    None => fail("mEq/L 应可换算")
  }
  assert_true(u_of("calcium", 2.3, "g/dL") is None)
}

///|
test "units：乳酸 mmol/L 与 mg/dL" {
  assert_eq(u_of("lactate", 2.0, "mmol/L"), Some((2.0, false, "mmol/L")))
  match u_of("lactate", 18.0, "mg/dL") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 1.99 && v < 2.01)
    }
    None => fail("mg/dL 应可换算")
  }
  assert_true(u_of("lactate", 2.0, "g/L") is None)
}

///|
test "units：血氨 μmol/L 与 μg/dL" {
  assert_eq(u_of("ammonia", 50.0, "μmol/L"), Some((50.0, false, "μmol/L")))
  assert_eq(u_of("ammonia", 50.0, "umol/L"), Some((50.0, false, "μmol/L")))
  match u_of("ammonia", 100.0, "μg/dL") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 58.0 && v < 59.0)
    }
    None => fail("μg/dL 应可换算")
  }
  assert_true(u_of("ammonia", 50.0, "mg/dL") is None)
}

///|
test "units：总胆红素 μmol/L 与 mg/dL" {
  assert_eq(u_of("bilirubin", 20.0, "μmol/L"), Some((20.0, false, "μmol/L")))
  match u_of("bilirubin", 2.0, "mg/dL") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 34.0 && v < 34.4)
    }
    None => fail("mg/dL 应可换算")
  }
  assert_true(u_of("bilirubin", 20.0, "g/L") is None)
}

///|
test "units：CK / 淀粉酶 U/L" {
  assert_eq(u_of("ck", 100.0, "U/L"), Some((100.0, false, "U/L")))
  assert_eq(u_of("ck", 100.0, "IU/L"), Some((100.0, false, "U/L")))
  assert_true(u_of("ck", 100.0, "mmol/L") is None)
  assert_eq(u_of("amylase", 80.0, "U/L"), Some((80.0, false, "U/L")))
  assert_true(u_of("amylase", 80.0, "g/L") is None)
}

///|
test "units：D-二聚体 mg/L FEU、ng/mL" {
  assert_eq(u_of("d_dimer", 4.0, "mg/L"), Some((4.0, false, "mg/L FEU")))
  assert_eq(u_of("d_dimer", 4.0, "mg/L FEU"), Some((4.0, false, "mg/L FEU")))
  assert_eq(u_of("d_dimer", 4.0, "ug/mL"), Some((4.0, false, "mg/L FEU")))
  match u_of("d_dimer", 4000.0, "ng/mL") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 3.99 && v < 4.01)
    }
    None => fail("ng/mL 应可换算")
  }
  assert_true(u_of("d_dimer", 4.0, "g/L") is None)
}

///|
test "units：纤维蛋白原 g/L 与 mg/dL" {
  assert_eq(u_of("fibrinogen", 3.0, "g/L"), Some((3.0, false, "g/L")))
  match u_of("fibrinogen", 300.0, "mg/dL") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 2.99 && v < 3.01)
    }
    None => fail("mg/dL 应可换算")
  }
  assert_true(u_of("fibrinogen", 3.0, "mmol/L") is None)
}

///|
test "units：白细胞 ×10⁹/L 与 /uL" {
  assert_eq(u_of("wbc", 7.0, "×10⁹/L"), Some((7.0, false, "*10^9/L")))
  assert_eq(u_of("wbc", 7.0, "10^9/L"), Some((7.0, false, "*10^9/L")))
  match u_of("wbc", 7000.0, "/uL") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 6.99 && v < 7.01)
    }
    None => fail("/uL 应可换算")
  }
  assert_eq(u_of("wbc", 1000000000.0, "/L"), Some((1.0, true, "*10^9/L")))
  assert_true(u_of("wbc", 7.0, "g/L") is None)
}

///|
test "units：APTT 秒与未知规则" {
  assert_eq(u_of("aptt", 30.0, "s"), Some((30.0, false, "s")))
  assert_eq(u_of("aptt", 30.0, "秒"), Some((30.0, false, "s")))
  assert_true(u_of("aptt", 30.0, "mmol/L") is None)
  // 未知规则 id → None
  assert_true(u_of("unknown_rule", 1.0, "mmol/L") is None)
}

///|
test "units：离子钙 / 碳酸氢盐 / 血氯 / 血镁 的换算与不识别" {
  // 离子钙 mEq/L ÷2
  match u_of("ionized_calcium", 4.6, "mEq/L") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 2.29 && v < 2.31)
    }
    None => fail("mEq/L 应可换算")
  }
  assert_true(u_of("ionized_calcium", 1.2, "mg/dL") is None)
  // 碳酸氢盐
  assert_eq(u_of("bicarbonate", 24.0, "mmol/L"), Some((24.0, false, "mmol/L")))
  assert_true(u_of("bicarbonate", 24.0, "g/L") is None)
  // 血氯 mg/dL ÷3.545
  match u_of("chloride", 355.0, "mg/dL") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 99.5 && v < 100.5)
    }
    None => fail("mg/dL 应可换算")
  }
  assert_true(u_of("chloride", 100.0, "g/L") is None)
  // 血镁 mg/dL ÷2.43、mEq/L ÷2
  match u_of("magnesium", 2.43, "mg/dL") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 0.99 && v < 1.01)
    }
    None => fail("mg/dL 应可换算")
  }
  match u_of("magnesium", 2.0, "mEq/L") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 0.99 && v < 1.01)
    }
    None => fail("mEq/L 应可换算")
  }
  assert_true(u_of("magnesium", 1.0, "g/L") is None)
}

///|
test "units：单位归一化（³ ² ／ ）与 PaO2/PaCO2 不识别、ALT/AST/PCT/NT-proBNP/磷 的 else 分支" {
  // ³ ² ／ 归一化：×10³/µL → x10^3/ul
  assert_eq(
    u_of("platelet", 100.0, "×10³/µL"),
    Some((100.0, false, "*10^9/L")),
  )
  assert_eq(
    u_of("platelet", 100.0, "x10³／uL"),
    Some((100.0, false, "*10^9/L")),
  )
  // PaO2/PaCO2 的单位不识别（走 else → None）
  assert_true(u_of("pao2", 90.0, "mmol/L") is None)
  assert_true(u_of("paco2", 40.0, "g/L") is None)
  // ALT / AST 不识别
  assert_true(u_of("alt", 100.0, "mmol/L") is None)
  assert_true(u_of("ast", 100.0, "mmol/L") is None)
  // 降钙素原不识别
  assert_true(u_of("procalcitonin", 5.0, "pg/mL") is None)
  // NT-proBNP 不识别
  assert_true(u_of("nt_probnp", 500.0, "ng/mL") is None)
  // 无机磷 mg/dL 换算 + 不识别
  match u_of("phosphorus", 3.097, "mg/dL") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 0.99 && v < 1.01)
    }
    None => fail("mg/dL 应可换算")
  }
  assert_true(u_of("phosphorus", 1.0, "g/L") is None)
}

///|
test "units：5 条新规则的单位换算与不识别" {
  // 总蛋白 g/L / g/dL / 其他
  assert_eq(u_of("total_protein", 70.0, "g/L"), Some((70.0, false, "g/L")))
  match u_of("total_protein", 7.0, "g/dL") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 69.0 && v < 71.0)
    }
    None => fail("g/dL 应可换算")
  }
  assert_true(u_of("total_protein", 70.0, "mmol/L") is None)
  // 白蛋白
  assert_eq(u_of("albumin", 45.0, "g/L"), Some((45.0, false, "g/L")))
  match u_of("albumin", 4.5, "g/dL") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 44.0 && v < 46.0)
    }
    None => fail("g/dL 应可换算")
  }
  assert_true(u_of("albumin", 45.0, "mmol/L") is None)
  // 尿素（mg/dL ÷6；BUN mg/dL ÷2.8）
  assert_eq(u_of("urea", 5.0, "mmol/L"), Some((5.0, false, "mmol/L")))
  match u_of("urea", 30.0, "mg/dL") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 4.9 && v < 5.1)
    }
    None => fail("mg/dL 应可换算")
  }
  match u_of("urea", 14.0, "bun mg/dL") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 4.9 && v < 5.1)
    }
    None => fail("bun mg/dL 应可换算")
  }
  assert_true(u_of("urea", 5.0, "g/L") is None)
  // 尿酸（mg/dL ×59.48）
  assert_eq(
    u_of("uric_acid", 400.0, "μmol/L"),
    Some((400.0, false, "μmol/L")),
  )
  match u_of("uric_acid", 10.0, "mg/dL") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 590.0 && v < 600.0)
    }
    None => fail("mg/dL 应可换算")
  }
  assert_true(u_of("uric_acid", 400.0, "g/L") is None)
  // 胆碱酯酶 U/L
  assert_eq(u_of("cholinesterase", 5000.0, "U/L"), Some((5000.0, false, "U/L")))
  assert_true(u_of("cholinesterase", 5000.0, "mmol/L") is None)
}

///|
test "units：肌红蛋白 / CK-MB / 红细胞压积 / 红细胞 / PT 的换算与不识别" {
  // 肌红蛋白 ng/mL、ng/L、μg/L、不识别
  assert_eq(u_of("myoglobin", 100.0, "ng/mL"), Some((100.0, false, "ng/mL")))
  match u_of("myoglobin", 500.0, "ng/L") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 0.49 && v < 0.51)
    }
    None => fail("ng/L 应可换算")
  }
  // 1 μg/L = 1 ng/mL（不是 ÷1000）：500 μg/L 仍是 500 ng/mL
  match u_of("myoglobin", 500.0, "μg/L") {
    Some((v, c, _)) => {
      assert_true(!c)
      assert_true(v > 499.0 && v < 501.0)
    }
    None => fail("μg/L 应可换算")
  }
  assert_true(u_of("myoglobin", 100.0, "mmol/L") is None)
  // CK-MB U/L 与不识别
  assert_eq(u_of("ckmb", 50.0, "U/L"), Some((50.0, false, "U/L")))
  assert_true(u_of("ckmb", 50.0, "mmol/L") is None)
  // 红细胞压积 % 与不识别
  assert_eq(u_of("hematocrit", 45.0, "%"), Some((45.0, false, "%")))
  assert_true(u_of("hematocrit", 45.0, "s") is None)
  // 红细胞 10^12/L 与 /uL（÷1e6）
  assert_eq(u_of("rbc", 5.0, "×10^12/L"), Some((5.0, false, "10^12/L")))
  match u_of("rbc", 5000000.0, "/uL") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 4.99 && v < 5.01)
    }
    None => fail("/uL 应可换算")
  }
  assert_true(u_of("rbc", 5.0, "g/L") is None)
  // PT 秒与不识别
  assert_eq(u_of("pt", 12.0, "s"), Some((12.0, false, "s")))
  assert_true(u_of("pt", 12.0, "mmol/L") is None)
}

///|
test "units：胆碱酯酶 kU/L → U/L（×1000）—— HCV 数据抓出的单位坑" {
  match u_of("cholinesterase", 8.26, "kU/L") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 8259.0 && v < 8261.0)
    }
    None => fail("kU/L 应可换算")
  }
  // 默认 U/L 不变
  assert_eq(u_of("cholinesterase", 8260.0, "U/L"), Some((8260.0, false, "U/L")))
}

///|
test "units：红细胞 million/uL（millions/cmm）= 10^12/L —— CKD 数据集抓出的单位" {
  assert_eq(u_of("rbc", 5.2, "million/uL"), Some((5.2, false, "10^12/L")))
  assert_eq(u_of("rbc", 4.8, "millions/cmm"), Some((4.8, false, "10^12/L")))
}

///|
test "units：甘油三酯 mg/dL → mmol/L 与不识别；ANC 单位换算与不识别" {
  assert_eq(u_of("triglyceride", 2.0, "mmol/L"), Some((2.0, false, "mmol/L")))
  match u_of("triglyceride", 885.7, "mg/dL") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 9.99 && v < 10.01)
    }
    None => fail("mg/dL 应可换算")
  }
  assert_true(u_of("triglyceride", 2.0, "U/L") is None)
  // ANC：×10^9/L 不变、/uL ÷1000、不识别 None
  assert_eq(u_of("anc", 4.0, "×10^9/L"), Some((4.0, false, "*10^9/L")))
  match u_of("anc", 300.0, "/uL") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 0.29 && v < 0.31)
    }
    None => fail("/uL 应可换算")
  }
  assert_eq(u_of("anc", 300000000.0, "/L"), Some((0.3, true, "*10^9/L")))
  assert_true(u_of("anc", 4.0, "mmol/L") is None)
}

///|
test "units：10^6/μL 不换算、/μL ÷1e6；上标 ⁶ ⁴ 归一化（BUGS_FOUND #38）" {
  // ×10^6/μL 就是 10^12/L：数值不变（旧版 ÷1e6 → 5.0 → 0.000005，误报红细胞危急值）
  assert_eq(u_of("rbc", 5.0, "×10^6/μL"), Some((5.0, false, "10^12/L")))
  assert_eq(u_of("rbc", 5.0, "10^6/uL"), Some((5.0, false, "10^12/L")))
  match u_of("rbc", 5000000.0, "/μL") {
    Some((v, c, _)) => {
      assert_true(c)
      assert_true(v > 4.99 && v < 5.01)
    }
    None => fail("/μL 应可换算")
  }
  // 上标 ⁶ 此前未映射（只有 ⁹ ³ ²）→ ×10⁶/μL 变成 x10⁶/ul 不识别；现在 → x10^6/ul
  assert_eq(u_of("rbc", 5.0, "×10⁶/μL"), Some((5.0, false, "10^12/L")))
  // ⁴ 也一样
  assert_eq(u_of("rbc", 5.0, "×10⁴/μL"), None)
}

///|
test "units：全角单位 ｍｍｏｌ／Ｌ、ｇ／Ｌ、％ 归一化（BUGS_FOUND #35）" {
  assert_eq(
    u_of("potassium", 6.8, "ｍｍｏｌ／Ｌ"),
    Some((6.8, false, "mmol/L")),
  )
  assert_eq(u_of("hemoglobin", 55.0, "ｇ／Ｌ"), Some((55.0, false, "g/L")))
  assert_eq(u_of("hematocrit", 65.0, "％"), Some((65.0, false, "%")))
  assert_eq(
    u_of("creatinine", 900.0, "ｕｍｏｌ／Ｌ"),
    Some((900.0, false, "umol/L")),
  )
}

///|
test "units：上标 ¹ ² 归一化（×10¹²/L 能识别；mmol/L² 归一化后仍不识别）" {
  assert_eq(u_of("rbc", 5.0, "×10¹²/L"), Some((5.0, false, "10^12/L")))
  assert_eq(u_of("rbc", 5.0, "x10¹²/L"), Some((5.0, false, "10^12/L")))
  // ² 不在任何合法单位组合里：归一化后仍是未知单位 → None
  assert_true(u_of("potassium", 4.0, "mmol/L²") is None)
}
