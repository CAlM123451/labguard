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
test "派生 eGFR：有肌酐+年龄+性别时算出，并按单位换算" {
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
  // 1 mg/dL = 88.4 μmol/L，应与直接输入 88.4 μmol/L 的公式结果一致。
  let mg = with_derived([
    { name: "肌酐", value: "1", unit: "mg/dL", range: "", },
  ])
  match (pick(mg, "egfr"), @labguard.ckd_epi_2021(88.4, 40.0, @labguard.Male)) {
    (Some(n), Some(expected)) =>
      assert_eq(n.value, @labguard.format_number(expected.egfr))
    _ => fail("mg/dL 肌酐应换算后派生")
  }
  // 不识别单位不能悄悄当作 μmol/L。
  let bad = with_derived([
    { name: "肌酐", value: "1", unit: "mg/L", range: "", },
  ])
  match pick(bad, "egfr") {
    Some(n) => {
      assert_eq(n.value, "—")
      assert_true(n.missing is Some(_))
    }
    None => fail("非法单位应走缺项路径")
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
test "派生校正钙：总钙 + 白蛋白（支持等价单位）" {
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
  let equivalent = @labguard.derive_notes(
    [
      { name: "总钙", value: "8.8", unit: "mg/dL", range: "", },
      { name: "白蛋白", value: "3", unit: "g/dL", range: "", },
    ],
    None,
    None,
  )
  match pick(equivalent, "corrected_calcium") {
    Some(n) => assert_eq(n.value, "2.4")
    None => fail("mg/dL 与 g/dL 应换算后派生")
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
test "派生渗透压：Na + 血糖 + 尿素（统一公式单位与 BUN 口径）" {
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
  // 99.099 mg/dL 血糖 = 5.5 mmol/L；30 mg/dL 尿素 = 5 mmol/L。
  let mg = @labguard.derive_notes(
    [
      { name: "血钠", value: "140", unit: "mmol/L", range: "", },
      { name: "血糖", value: "99.099", unit: "mg/dL", range: "", },
      { name: "尿素", value: "30", unit: "mg/dL", range: "", },
    ],
    None,
    None,
  )
  match pick(mg, "osmolarity") {
    Some(n) => assert_eq(n.value, "290.5")
    None => fail("等价 mg/dL 输入应得到相同渗透压")
  }
  // BUN 14 mg/dL 同样对应尿素 5 mmol/L，不能按尿素 mg/dL ÷6。
  let bun = @labguard.derive_notes(
    [
      { name: "血钠", value: "140", unit: "mmol/L", range: "", },
      { name: "血糖", value: "5.5", unit: "mmol/L", range: "", },
      { name: "BUN", value: "14", unit: "mg/dL", range: "", },
    ],
    None,
    None,
  )
  match pick(bun, "osmolarity") {
    Some(n) => assert_eq(n.value, "290.5")
    None => fail("BUN 应按尿素氮口径换算")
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

///|
test "derived_to_json：结构合法、可解析、字段齐全" {
  let items : Array[@labguard.LabItem] = [
    { name: "肌酐", value: "80", unit: "μmol/L", range: "57-97", },
    { name: "总钙", value: "2.20", unit: "mmol/L", range: "2.11-2.52", },
    { name: "白蛋白", value: "30", unit: "g/L", range: "40-55", },
  ]
  let notes = @labguard.derive_notes(items, Some(40.0), Some(@labguard.Male))
  let j = @labguard.derived_to_json(notes)
  let s = j.stringify(indent=2)
  assert_true(@json.valid(s))
  // 解析回来：数组长度 = 派生条数，每条有 id/label/value/unit/note
  match (Some(@json.parse(s)) catch { _ => None }) {
    Some(Array(arr)) => {
      assert_eq(arr.length(), notes.length())
      match arr[0] {
        Object(m) => {
          assert_true(m.contains("id"))
          assert_true(m.contains("label"))
          assert_true(m.contains("value"))
          assert_true(m.contains("unit"))
          assert_true(m.contains("note"))
        }
        _ => fail("应为对象")
      }
    }
    _ => fail("应为数组")
  }
}

///|
test "derived_to_json：含引号/特殊字符也能被正确转义（不再手工拼接）" {
  // note 里含「双引号」与反斜杠，手工拼接会破坏 JSON；@json 会正确转义
  let notes : Array[@labguard.DerivedNote] = [
    {
      id: "t",
      label: "测试\"引号\"",
      value: "1",
      unit: "x",
      note: "路径 C://a//b",
      missing: None,
    },
  ]
  let s = @labguard.derived_to_json(notes).stringify()
  assert_true(@json.valid(s))
  match (Some(@json.parse(s)) catch { _ => None }) {
    Some(Array(arr)) =>
      match arr[0] {
        Object(m) =>
          match m.get("label") {
            Some(String(v)) => assert_eq(v, "测试\"引号\"")
            _ => fail("label 应回读为原字符串")
          }
        _ => fail("应为对象")
      }
    _ => fail("应为数组")
  }
}

///|
test "derived_to_text / derived_to_markdown 输出关键行" {
  let items : Array[@labguard.LabItem] = [
    { name: "总钙", value: "2.20", unit: "mmol/L", range: "2.11-2.52", },
    { name: "白蛋白", value: "30", unit: "g/L", range: "40-55", },
  ]
  let notes = @labguard.derive_notes(items, None, None)
  let t = @labguard.derived_to_text(notes)
  assert_true(t.contains("派生指标："))
  assert_true(t.contains("白蛋白校正钙"))
  let md = @labguard.derived_to_markdown(notes)
  assert_true(md.contains("## 派生指标"))
  assert_true(md.contains("| 指标 | 数值 | 单位 | 说明 |"))
}

///|
test "派生：输入越界走「输入超出范围」分支（校正钙/AG/渗透压/HCO3/SBE）" {
  // 总钙 0 + 白蛋白 40 → corrected_calcium None 分支
  let a : Array[@labguard.LabItem] = [
    { name: "总钙", value: "0", unit: "mmol/L", range: "", },
    { name: "白蛋白", value: "40", unit: "g/L", range: "", },
  ]
  let na = @labguard.derive_notes(a, None, None)
  match pick(na, "corrected_calcium") {
    Some(n) => {
      assert_eq(n.value, "—")
      assert_true(n.note.contains("超出范围"))
    }
    None => fail("应有 corrected_calcium")
  }
  // Na 0 + Cl 100 + HCO3 24 → anion_gap None 分支
  let b : Array[@labguard.LabItem] = [
    { name: "血钠", value: "0", unit: "mmol/L", range: "", },
    { name: "血氯", value: "100", unit: "mmol/L", range: "", },
    { name: "HCO3", value: "24", unit: "mmol/L", range: "", },
  ]
  let nb = @labguard.derive_notes(b, None, None)
  match pick(nb, "anion_gap") {
    Some(n) => assert_true(n.note.contains("超出范围"))
    None => fail("应有 anion_gap")
  }
  // Na 0 + 血糖 5 + 尿素 5 → osmolarity None 分支
  let c : Array[@labguard.LabItem] = [
    { name: "血钠", value: "0", unit: "mmol/L", range: "", },
    { name: "血糖", value: "5", unit: "mmol/L", range: "", },
    { name: "尿素", value: "5", unit: "mmol/L", range: "", },
  ]
  let nc = @labguard.derive_notes(c, None, None)
  match pick(nc, "osmolarity") {
    Some(n) => assert_true(n.note.contains("超出范围"))
    None => fail("应有 osmolarity")
  }
  // pH 5.0 + PaCO2 40 → hco3_calc None 分支
  let d : Array[@labguard.LabItem] = [
    { name: "pH", value: "5.0", unit: "", range: "", },
    { name: "PaCO2", value: "40", unit: "mmHg", range: "", },
  ]
  let nd = @labguard.derive_notes(d, None, None)
  match pick(nd, "hco3_calc") {
    Some(n) => assert_true(n.note.contains("超出范围"))
    None => fail("应有 hco3_calc")
  }
  // pH 5.0 + 实测 HCO3 24 → SBE None 分支
  let e : Array[@labguard.LabItem] = [
    { name: "pH", value: "5.0", unit: "", range: "", },
    { name: "HCO3", value: "24", unit: "mmol/L", range: "", },
  ]
  let ne = @labguard.derive_notes(e, None, None)
  match pick(ne, "sbe") {
    Some(n) => assert_true(n.note.contains("超出范围"))
    None => fail("应有 sbe")
  }
}

///|
test "派生 eGFR：缺肌酐但给了年龄/性别 → miss 拼接含「缺肌酐、性别」" {
  let items : Array[@labguard.LabItem] = [
    { name: "血钠", value: "140", unit: "mmol/L", range: "137-147", },
  ]
  let notes = @labguard.derive_notes(items, Some(40.0), None)
  match pick(notes, "egfr") {
    Some(n) => {
      // 缺肌酐 → "缺肌酐"；age 有值；sex 缺 → miss 非空 → 走 "、" 拼接
      assert_true(n.note.contains("缺肌酐"))
      assert_true(n.note.contains("性别"))
      assert_eq(n.value, "—")
    }
    None => fail("应有 egfr")
  }
}

///|
test "派生 eGFR：只有 sex 缺（miss 为空）→ 走「缺性别」而非拼接" {
  let items : Array[@labguard.LabItem] = [
    { name: "肌酐", value: "80", unit: "μmol/L", range: "57-97", },
  ]
  let notes = @labguard.derive_notes(items, Some(40.0), None)
  match pick(notes, "egfr") {
    Some(n) =>
      // crea 有、age 有、sex 缺 → miss 初始为空 → 走 "缺性别"
      assert_true(n.note.contains("缺性别"))
    None => fail("应有 egfr")
  }
}

///|
test "派生 eGFR：有胱抑素 C 时输出联合式；只有胱抑素 C 时输出 cys 式；仅有肌酐时不出 cys 条目" {
  // 肌酐 + 胱抑素 C + 年龄 + 性别 → egfr_crcys（egfr 常规式也照旧输出）
  let items : Array[@labguard.LabItem] = [
    { name: "肌酐", value: "80", unit: "μmol/L", range: "57-97", },
    { name: "胱抑素C", value: "0.8", unit: "mg/L", range: "0-1.0", },
  ]
  let notes = with_derived(items)
  match pick(notes, "egfr_crcys") {
    Some(n) => {
      assert_eq(n.missing, None)
      assert_true(n.note.contains("G1"))
      assert_true(n.note.contains("联合"))
    }
    None => fail("应有 egfr_crcys 派生结果")
  }
  match pick(notes, "egfr_cys") {
    Some(_) => fail("有肌酐时不应单独输出 egfr_cys")
    None => ()
  }
  // 只有胱抑素 C（无肌酐）→ egfr_cys；常规 egfr 标缺肌酐
  let only_cys : Array[@labguard.LabItem] = [
    { name: "胱抑素C", value: "0.8", unit: "mg/L", range: "0-1.0", },
  ]
  let n2 = with_derived(only_cys)
  match pick(n2, "egfr_cys") {
    Some(n) => {
      assert_eq(n.missing, None)
      assert_true(n.note.contains("G1"))
    }
    None => fail("应有 egfr_cys 派生结果")
  }
  match pick(n2, "egfr") {
    Some(n) => assert_true(n.note.contains("缺肌酐"))
    None => fail("应有 egfr 条目（缺肌酐）")
  }
  // 胱抑素 C 非法（0）→ egfr_crcys 走 None 分支（标超出范围）
  let bad : Array[@labguard.LabItem] = [
    { name: "肌酐", value: "80", unit: "μmol/L", range: "57-97", },
    { name: "CysC", value: "0", unit: "mg/L", range: "0-1.0", },
  ]
  let n3 = with_derived(bad)
  match pick(n3, "egfr_crcys") {
    Some(n) => {
      assert_true(n.note.contains("超出"))
      assert_true(n.missing is Some(_))
    }
    None => fail("应有 egfr_crcys 条目")
  }
  // 只有胱抑素 C 且非法 → egfr_cys None 分支；缺性别 → 两个 cys 条目都不出
  let bad2 : Array[@labguard.LabItem] = [
    { name: "胱抑素C", value: "-1", unit: "mg/L", range: "0-1.0", },
  ]
  let n4 = with_derived(bad2)
  match pick(n4, "egfr_cys") {
    Some(n) => assert_true(n.note.contains("超出"))
    None => fail("应有 egfr_cys 条目")
  }
  let no_sex = @labguard.derive_notes(only_cys, Some(40.0), None)
  assert_true(pick(no_sex, "egfr_cys") is None)
  assert_true(pick(no_sex, "egfr_crcys") is None)
  // 胱抑素 C 单位不是 mg/L 时不派生，避免把其它量纲直接代入。
  let bad_unit = with_derived([
    { name: "胱抑素C", value: "0.8", unit: "g/L", range: "", },
  ])
  assert_true(pick(bad_unit, "egfr_cys") is None)
  assert_true(pick(bad_unit, "egfr_crcys") is None)
}
