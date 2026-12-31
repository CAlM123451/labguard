// 复核模式（audit）：仪器判定 vs 国标判定的对照测试。

///|
test "instrument_flag：↑/↓/正常/空 归一化" {
  assert_eq(@labguard.instrument_flag("↑"), @labguard.IHigh)
  assert_eq(@labguard.instrument_flag("高"), @labguard.IHigh)
  assert_eq(@labguard.instrument_flag("H"), @labguard.IHigh)
  assert_eq(@labguard.instrument_flag("↓"), @labguard.ILow)
  assert_eq(@labguard.instrument_flag("低"), @labguard.ILow)
  assert_eq(@labguard.instrument_flag("正常"), @labguard.INormal)
  assert_eq(@labguard.instrument_flag("N"), @labguard.INormal)
  assert_eq(@labguard.instrument_flag(""), @labguard.IUnknown)
  assert_eq(@labguard.instrument_flag("?"), @labguard.IUnknown)
}

///|
test "audit：仪器判「高」但国标判正常 → 不一致（例：血钾 5.4，仪器区间 3.5-5.5，国标 3.5-5.3）" {
  // 30 岁男性血清钾国标 3.5-5.3；5.4 > 5.3 → 国标 HighN（一致）
  // 用例改成国标 Normal 而仪器 High：血钾 5.2？5.2<5.3 → 国标 Normal；若仪器标 ↑ → 不一致
  let r = @labguard.audit_items(
    "血清钾 | 5.2 | mmol/L | ↑\n",
    30.0,
    @labguard.Male,
  )
  assert_eq(r.total, 1)
  assert_eq(r.inconsistent, 1)
  assert_eq(r.rows[0].verdict, "不一致")
  assert_true(r.rows[0].instrument == @labguard.IHigh)
  assert_eq(r.rows[0].ours, Some(@labguard.NormalN))
}

///|
test "audit：一致 + 等价单位换算 + 异量纲/未知项目未覆盖" {
  let text = "血清钾 | 6.0 | mmol/L | 高\n血清钠 | 140 | mmol/L | 正常\n未知项目 | 1 | x | ↑\n血糖 | 100 | mg/dL | 正常\n血糖 | 100 | g/dL | 正常\n尿素氮 | 14 | mg/dL | 正常\nBlood Urea Nitrogen | 14 | mg/dL | 正常\n总胆红素 | 1 | mg/dL | 正常\n无机磷 | 3.097 | mg/dL | 正常\nHCO3 | 24 | mEq/L | 正常\n"
  let r = @labguard.audit_items(text, 30.0, @labguard.Male)
  assert_eq(r.total, 10)
  assert_eq(r.consistent, 8)
  assert_eq(r.inconsistent, 0)
  assert_eq(r.uncovered, 2)
  assert_eq(r.rows[2].verdict, "未覆盖")
  assert_true(r.rows[2].ours is None)
  // 100 mg/dL ÷18.018 ≈ 5.55 mmol/L，按国标应正常，而不是误判高。
  assert_eq(r.rows[3].verdict, "一致")
  assert_eq(r.rows[3].ours, Some(@labguard.NormalN))
  assert_true(r.rows[3].note.contains("结果换算为"))
  // g/dL 不是本库支持的血糖单位，安全走未覆盖，不直接比较数值。
  assert_eq(r.rows[4].verdict, "未覆盖")
  assert_true(r.rows[4].ours is None)
  // 尿素氮 14 mg/dL ÷2.8 = 尿素 5 mmol/L，覆盖 BUN 专用换算路径。
  assert_eq(r.rows[5].verdict, "一致")
  assert_eq(r.rows[5].ours, Some(@labguard.NormalN))
  assert_eq(r.rows[6].verdict, "一致")
  assert_eq(r.rows[6].ours, Some(@labguard.NormalN))
  // analyte ID 与单位规则 ID 不同名时也要正确换算。
  assert_eq(r.rows[7].verdict, "一致")
  assert_eq(r.rows[8].verdict, "一致")
  assert_eq(r.rows[9].verdict, "一致")
  // 即使区间表元数据与换算结果量纲不一致，也必须拒绝判定。
  let inconsistent_row : @labguard.IntervalRow = {
    analyte: "glucose",
    label: "测试项目",
    unit: "mg/dL",
    low: 70.0,
    high: 99.0,
    age_min: 18.0,
    age_max: 130.0,
    sex: "any",
    source: "测试",
    loinc: "-",
  }
  assert_true(
    @labguard.normalize_interval_value(
      "血糖", inconsistent_row, 5.5, "mmol/L",
    )
    is None,
  )
}

///|
test "audit：仪器未给判定 → 「未判」，不计一致/不一致" {
  let r = @labguard.audit_items(
    "血清钾 | 4.0 | mmol/L | \n",
    30.0,
    @labguard.Female,
  )
  assert_eq(r.total, 1)
  assert_eq(r.consistent, 0)
  assert_eq(r.inconsistent, 0)
  assert_eq(r.rows[0].verdict, "未判")
}

///|
test "audit_to_text：含不一致时输出「!」行" {
  let r = @labguard.audit_items(
    "血清钾 | 5.2 | mmol/L | ↑\n",
    30.0,
    @labguard.Male,
  )
  let t = @labguard.audit_to_text(r)
  assert_true(t.contains("复核 1 条"))
  assert_true(t.contains("不一致 1"))
  assert_true(t.contains("!"))
}

///|
test "diff_interval：国标 vs 本院区间，异常计数差" {
  // 血钾 国标 3.5-5.3；本院 3.5-5.5；样本 5.0/5.4/6.0 → 国标异常 2（5.4、6.0），本院异常 1（6.0）
  let s : Array[Double] = [5.0, 5.4, 6.0]
  match
    @labguard.diff_interval("血清钾", 30.0, @labguard.Male, s, 3.5, 5.5) {
    Some(d) => {
      assert_eq(d.n, 3)
      assert_eq(d.std_abnormal, 2)
      assert_eq(d.local_abnormal, 1)
      assert_true(@labguard.interval_diff_to_text(d).contains("国标"))
    }
    None => fail("应有结果")
  }
  // 更宽的样本：5.4 在国标外、本院内 → 国标异常 1、本院异常 0
  let s2 : Array[Double] = [5.0, 5.4]
  match
    @labguard.diff_interval("血清钾", 30.0, @labguard.Male, s2, 3.5, 5.5) {
    Some(d) => {
      assert_eq(d.std_abnormal, 1)
      assert_eq(d.local_abnormal, 0)
    }
    None => fail("应有结果")
  }
  assert_true(
    @labguard.diff_interval("不存在", 30.0, @labguard.Male, s, 1.0, 2.0)
    is None,
  )
}

///|
test "audit：仪器判低/高 vs 国标 的各种组合（覆盖全部分支）" {
  // 仪器 ↓（低） vs 国标 低 → 一致；vs 正常 → 不一致
  let r1 = @labguard.audit_items(
    "血清钾 | 3.2 | mmol/L | ↓\n",
    30.0,
    @labguard.Male,
  )
  assert_eq(r1.consistent, 1)
  let r2 = @labguard.audit_items(
    "血清钾 | 3.6 | mmol/L | ↓\n",
    30.0,
    @labguard.Male,
  )
  assert_eq(r2.inconsistent, 1)
  // 仪器 ↑（高） vs 国标 低 → 不一致（血钾 3.2 国标低，仪器却标高）
  let r3 = @labguard.audit_items(
    "血清钾 | 3.2 | mmol/L | ↑\n",
    30.0,
    @labguard.Male,
  )
  assert_eq(r3.inconsistent, 1)
  // 仪器 正常 vs 国标 高 → 不一致（血钾 5.4）
  let r4 = @labguard.audit_items(
    "血清钾 | 5.4 | mmol/L | 正常\n",
    30.0,
    @labguard.Male,
  )
  assert_eq(r4.inconsistent, 1)
  // 仪器 正常 vs 国标 低 → 不一致（血钾 3.2）
  let r5 = @labguard.audit_items(
    "血清钾 | 3.2 | mmol/L | 正常\n",
    30.0,
    @labguard.Male,
  )
  assert_eq(r5.inconsistent, 1)
  // 仪器 低 vs 国标 高 → 不一致（血钾 5.4，仪器标 ↓）
  let r6 = @labguard.audit_items(
    "血清钾 | 5.4 | mmol/L | ↓\n",
    30.0,
    @labguard.Male,
  )
  assert_eq(r6.inconsistent, 1)
}

///|
test "parse_audit_items：BOM / 注释 / 空行 / Tab 分隔 / 不足 4 列 跳过" {
  let text = "\u{FEFF}# 注释\n\n血清钾\t4.0\tmmol/L\t正常\n只有三列 | 1 | x\n"
  let items = @labguard.parse_audit_items(text)
  assert_eq(items.length(), 1)
  let (n, v, u, f) = items[0]
  assert_eq(n, "血清钾")
  assert_eq(v, "4.0")
  assert_eq(u, "mmol/L")
  assert_true(f == @labguard.INormal)
}

///|
test "audit_to_text：含 低/高/未判 的 flag_text 分支" {
  // 用 低 值（仪器 ↓、国标低 → 一致）与 未判（空 → 未判）
  let r = @labguard.audit_items(
    "血清钾 | 3.2 | mmol/L | ↓\n血清钠 | 140 | mmol/L | \n",
    30.0,
    @labguard.Male,
  )
  let t = @labguard.audit_to_text(r)
  assert_true(t.contains("复核 2 条"))
  // 未判的那条走 flag_text(IUnknown)
  assert_true(r.rows[1].verdict == "未判")
}
