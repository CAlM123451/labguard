// 派生指标自动识别测试（eGFR / 校正钙 / AG / 渗透压）。

///|
/// 在派生结果里按 id 找一条（Array 没有 find 方法，自写）。
fn pick(
  notes : Array[@labguard.DerivedNote],
  id : String,
) -> @labguard.DerivedNote? {
  for n in notes {
    if n.id == id {
      return Some(n)
    }
  }
  None
}

///|
fn with_derived(
  items : Array[@labguard.LabItem],
) -> Array[@labguard.DerivedNote] {
  @labguard.derive_notes(items, Some(40.0), Some(@labguard.Male))
}

///|
test "派生 eGFR：有肌酐+年龄+性别时算出" {
  let items : Array[@labguard.LabItem] = [
    { name: "肌酐", value: "80", unit: "μmol/L", range: "57-97", },
  ]
  let notes = with_derived(items)
  match pick(notes, "egfr") {
    Some(n) => {
      assert_eq(n.missing, None)
      assert_true(n.value != "—")
      assert_true(n.note.contains("G1") || n.note.contains("G2"))
    }
    None => fail("应有 egfr 派生结果")
  }
}

///|
test "派生 eGFR：缺年龄/性别时标注缺项不硬算" {
  let items : Array[@labguard.LabItem] = [
    { name: "肌酐", value: "80", unit: "μmol/L", range: "57-97", },
  ]
  let notes = @labguard.derive_notes(items, None, None)
  match pick(notes, "egfr") {
    Some(n) => {
      assert_eq(n.value, "—")
      assert_true(n.missing is Some(_))
      assert_true(n.note.contains("未计算"))
    }
    None => fail("应有 egfr 条目（带缺失原因）")
  }
}

///|
test "派生校正钙：总钙 + 白蛋白" {
  let items : Array[@labguard.LabItem] = [
    { name: "总钙", value: "2.20", unit: "mmol/L", range: "2.11-2.52", },
    { name: "白蛋白", value: "30", unit: "g/L", range: "40-55", },
  ]
  let notes = @labguard.derive_notes(items, None, None)
  match pick(notes, "corrected_calcium") {
    Some(n) => {
      assert_eq(n.value, "2.4")
      assert_eq(n.missing, None)
    }
    None => fail("应有 corrected_calcium")
  }
}

///|
test "派生阴离子间隙：Na + Cl + HCO3" {
  let items : Array[@labguard.LabItem] = [
    { name: "血钠", value: "140", unit: "mmol/L", range: "137-147", },
    { name: "血氯", value: "100", unit: "mmol/L", range: "99-110", },
    { name: "HCO3", value: "24", unit: "mmol/L", range: "22-27", },
  ]
  let notes = @labguard.derive_notes(items, None, None)
  match pick(notes, "anion_gap") {
    Some(n) => {
      assert_eq(n.value, "16")
      assert_eq(n.missing, None)
    }
    None => fail("应有 anion_gap")
  }
}

///|
test "派生渗透压：Na + 血糖 + 尿素" {
  let items : Array[@labguard.LabItem] = [
    { name: "血钠", value: "140", unit: "mmol/L", range: "137-147", },
    { name: "血糖", value: "5.5", unit: "mmol/L", range: "3.9-6.1", },
    { name: "尿素", value: "5.0", unit: "mmol/L", range: "3.1-8.0", },
  ]
  let notes = @labguard.derive_notes(items, None, None)
  match pick(notes, "osmolarity") {
    Some(n) => {
      assert_eq(n.value, "290.5")
      assert_eq(n.missing, None)
    }
    None => fail("应有 osmolarity")
  }
}

///|
test "缺项时不硬算：无白蛋白则校正钙标缺项" {
  let items : Array[@labguard.LabItem] = [
    { name: "总钙", value: "2.20", unit: "mmol/L", range: "2.11-2.52", },
  ]
  let notes = @labguard.derive_notes(items, None, None)
  match pick(notes, "corrected_calcium") {
    Some(n) => {
      assert_eq(n.value, "—")
      assert_true(n.missing is Some(_))
    }
    None => fail("应有 corrected_calcium 条目")
  }
}

///|
test "血气派生：pH + PaCO2 推 HCO3⁻，并估算 SBE" {
  let items : Array[@labguard.LabItem] = [
    { name: "pH", value: "7.40", unit: "", range: "7.35-7.45", },
    { name: "PaCO2", value: "40", unit: "mmHg", range: "35-45", },
  ]
  let notes = @labguard.derive_notes(items, None, None)
  match pick(notes, "hco3_calc") {
    Some(n) => {
      assert_eq(n.missing, None)
      assert_true(n.value == "24.02" || n.value == "24")
    }
    None => fail("应有 hco3_calc")
  }
  match pick(notes, "sbe") {
    Some(n) => {
      // 用推算 HCO3⁻(24.02) 代入 SBE → 约 −0.35（不是 0；0 需实测 HCO3 24.4）
      assert_eq(n.missing, None)
      assert_true(n.value == "-0.35")
    }
    None => fail("应有 sbe")
  }
}

///|
test "血气派生：有实测 HCO3⁻ 时 SBE 用实测值（优先于推算）" {
  let items : Array[@labguard.LabItem] = [
    { name: "pH", value: "7.10", unit: "", range: "7.35-7.45", },
    { name: "PaCO2", value: "80", unit: "mmHg", range: "35-45", },
    { name: "HCO3", value: "24.0", unit: "mmol/L", range: "22-27", },
  ]
  let notes = @labguard.derive_notes(items, None, None)
  match pick(notes, "sbe") {
    Some(n) => {
      // SBE = 0.9287 × (24.0 − 24.4 + 14.83 × (7.10 − 7.40)) = −4.503
      assert_true(n.value == "-4.5" || n.value == "-4.50")
      assert_true(n.note.contains("用实测"))
    }
    None => fail("应有 sbe")
  }
}

///|
test "血气派生：缺 PaCO2 时不推 HCO3⁻，也不硬算 SBE" {
  let items : Array[@labguard.LabItem] = [
    { name: "pH", value: "7.40", unit: "", range: "7.35-7.45", },
  ]
  let notes = @labguard.derive_notes(items, None, None)
  assert_true(pick(notes, "hco3_calc") is None)
  assert_true(pick(notes, "sbe") is None)
}

///|
test "派生：非数字肌酐（应返回缺项路径，不崩）" {
  let items : Array[@labguard.LabItem] = [
    { name: "肌酐", value: "待复查", unit: "μmol/L", range: "57-97", },
  ]
  let notes = @labguard.derive_notes(items, Some(40.0), Some(@labguard.Male))
  // 值不是数字 → find_value 返回 None → 走「缺肌酐」分支
  match pick(notes, "egfr") {
    Some(n) => assert_true(n.missing is Some(_))
    None => fail("应有 egfr 条目")
  }
}

///|
test "派生：eGFR 输入越界（年龄 10 岁）走「超出范围」分支" {
  let items : Array[@labguard.LabItem] = [
    { name: "肌酐", value: "80", unit: "μmol/L", range: "57-97", },
  ]
  let notes = @labguard.derive_notes(items, Some(10.0), Some(@labguard.Male))
  match pick(notes, "egfr") {
    Some(n) => {
      assert_eq(n.value, "—")
      assert_true(n.note.contains("超出"))
    }
    None => fail("应有 egfr")
  }
}

///|
test "派生：阴离子间隙缺 HCO3 时不输出" {
  let items : Array[@labguard.LabItem] = [
    { name: "血钠", value: "140", unit: "mmol/L", range: "137-147", },
    { name: "血氯", value: "100", unit: "mmol/L", range: "99-110", },
  ]
  let notes = @labguard.derive_notes(items, None, None)
  assert_true(pick(notes, "anion_gap") is None)
}
