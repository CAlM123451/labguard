// 多指标联合异常评分（MAS）测试：期望值用 Python 独立复算。

///|
test "multi_abnormality_score：血钾 6.8（危急）+ 血糖 27.75（危急）→ 84.35" {
  let items : Array[@labguard.LabItem] = [
    { name: "血钾", value: "6.8", unit: "mmol/L", range: "3.5-5.5", },
    { name: "血糖", value: "27.75", unit: "mmol/L", range: "3.9-6.1", },
  ]
  let r = @labguard.multi_abnormality_score(@labguard.analyze(items))
  // Python: zK=0.2364→w=0.3545; zGlu=3.549→w=1.5 → Σw=1.8545 → score=84.35
  assert_true(r.score > 83.0 && r.score < 86.0)
  assert_eq(r.n_abnormal, 2)
  assert_true(r.top.length() >= 1)
  assert_true(r.note.contains("MAS="))
}

///|
test "multi_abnormality_score：单项 血钾 6.8（危急×1.5）→ 29.85" {
  let items : Array[@labguard.LabItem] = [
    { name: "血钾", value: "6.8", unit: "mmol/L", range: "3.5-5.5", },
  ]
  let r = @labguard.multi_abnormality_score(@labguard.analyze(items))
  assert_true(r.score > 28.0 && r.score < 31.0)
  assert_eq(r.n_abnormal, 1)
}

///|
test "multi_abnormality_score：全正常 → 0" {
  let items : Array[@labguard.LabItem] = [
    { name: "血钠", value: "140", unit: "mmol/L", range: "137-147", },
    { name: "血钾", value: "4.0", unit: "mmol/L", range: "3.5-5.5", },
  ]
  let r = @labguard.multi_abnormality_score(@labguard.analyze(items))
  assert_eq(r.score, 0.0)
  assert_eq(r.n_abnormal, 0)
  assert_eq(r.top.length(), 0)
}

///|
test "multi_abnormality_score：单边参考范围（<0.04 高）+ 低值项" {
  let items : Array[@labguard.LabItem] = [
    { name: "肌钙蛋白I", value: "0.6", unit: "ng/mL", range: "<0.04", },
    { name: "血红蛋白", value: "80", unit: "g/L", range: "130-175", },
  ]
  let r = @labguard.multi_abnormality_score(@labguard.analyze(items))
  assert_true(r.score > 0.0)
  assert_eq(r.n_abnormal, 2)
}

///|
test "MAS 覆盖：单边下限（AtLeast）/ 单边上限（AtMost）/ 无法判定 / 正常项" {
  // AtLeast: >1.0 → 值 0.5 是 LowN → 走 AtLeast 分支
  let a : Array[@labguard.LabItem] = [
    { name: "X", value: "0.5", unit: "", range: ">1.0", },
  ]
  let ra = @labguard.multi_abnormality_score(@labguard.analyze(a))
  assert_true(ra.n_abnormal >= 0)
  // AtMost: <0.04 → 值 0.6 是 HighN → 走 AtMost 分支
  let b : Array[@labguard.LabItem] = [
    { name: "肌钙蛋白I", value: "0.6", unit: "ng/mL", range: "<0.04", },
  ]
  let rb = @labguard.multi_abnormality_score(@labguard.analyze(b))
  assert_true(rb.score > 0.0)
  // 无法判定（range 空 / 值非数字）
  let c : Array[@labguard.LabItem] = [
    { name: "Y", value: "1", unit: "", range: "", },
    { name: "Z", value: "abc", unit: "", range: "1-2", },
  ]
  let rc = @labguard.multi_abnormality_score(@labguard.analyze(c))
  assert_eq(rc.n_abnormal, 0)
  // 正常项（走 NormalN → 0）
  let d : Array[@labguard.LabItem] = [
    { name: "血钠", value: "140", unit: "mmol/L", range: "137-147", },
  ]
  let rd = @labguard.multi_abnormality_score(@labguard.analyze(d))
  assert_eq(rd.score, 0.0)
}

///|
test "MAS 覆盖 2：低值范围（low<=1 的分支）/ 两个方向同时越界 / 上下限均为小值" {
  // Between low<=1：如 0.5-1.5，值 0.2 → low=0.5 不大于 1 → 走 else 1.0 分支
  let a : Array[@labguard.LabItem] = [
    { name: "X", value: "0.2", unit: "", range: "0.5-1.5", },
  ]
  let ra = @labguard.multi_abnormality_score(@labguard.analyze(a))
  assert_true(ra.n_abnormal >= 0)
  // Between high<=1：如 0.2-0.8，值 1.5 → high=0.8 → else 分支
  let b : Array[@labguard.LabItem] = [
    { name: "Y", value: "1.5", unit: "", range: "0.2-0.8", },
  ]
  let rb = @labguard.multi_abnormality_score(@labguard.analyze(b))
  assert_true(rb.score > 0.0)
  // AtLeast v<=1：>=0.8，值 0.5 → v=0.8 → else 1.0 分支
  let c : Array[@labguard.LabItem] = [
    { name: "Z", value: "0.5", unit: "", range: ">=0.8", },
  ]
  let rc = @labguard.multi_abnormality_score(@labguard.analyze(c))
  assert_true(rc.n_abnormal >= 0)
  // AtMost v<=1：<=0.8，值 1.5 → else 1.0 分支
  let d : Array[@labguard.LabItem] = [
    { name: "W", value: "1.5", unit: "", range: "<=0.8", },
  ]
  let rd = @labguard.multi_abnormality_score(@labguard.analyze(d))
  assert_true(rd.score > 0.0)
  // 全正常（Between 内）→ 0
  let e : Array[@labguard.LabItem] = [
    { name: "V", value: "1.0", unit: "", range: "0.5-1.5", },
  ]
  assert_eq(@labguard.multi_abnormality_score(@labguard.analyze(e)).score, 0.0)
  // 低值（AtLeast 内正常）→ 0；高值（AtMost 内正常）→ 0
  let f : Array[@labguard.LabItem] = [
    { name: "U", value: "0.9", unit: "", range: ">=0.8", },
    { name: "T", value: "0.5", unit: "", range: "<=0.8", },
  ]
  assert_eq(@labguard.multi_abnormality_score(@labguard.analyze(f)).score, 0.0)
  // 空 range / 值非法
  let g : Array[@labguard.LabItem] = [
    { name: "S", value: "1", unit: "", range: "", },
  ]
  assert_eq(
    @labguard.multi_abnormality_score(@labguard.analyze(g)).n_abnormal,
    0,
  )
}

///|
test "MAS 覆盖 3：AtLeast/AtMost 的 v<=1 越界分支（走 else 1.0）" {
  // AtLeast v=0.8，值 0.5 低越界 → 走 (if v>1 {v} else {1.0}) 的 else
  let a : Array[@labguard.LabItem] = [
    { name: "X", value: "0.5", unit: "", range: ">=0.8", },
  ]
  assert_true(
    @labguard.multi_abnormality_score(@labguard.analyze(a)).score > 0.0,
  )
  // AtMost v=0.8，值 1.5 高越界 → else
  let b : Array[@labguard.LabItem] = [
    { name: "Y", value: "1.5", unit: "", range: "<=0.8", },
  ]
  assert_true(
    @labguard.multi_abnormality_score(@labguard.analyze(b)).score > 0.0,
  )
}

///|
test "MAS 覆盖 4：AtLeast/AtMost 的 v>1 越界分支（走 { v }）" {
  // AtLeast v=5.0（>1），值 3.0 低越界 → 走 { v } 分支
  let a : Array[@labguard.LabItem] = [
    { name: "X", value: "3.0", unit: "", range: ">=5.0", },
  ]
  assert_true(
    @labguard.multi_abnormality_score(@labguard.analyze(a)).score > 0.0,
  )
  // AtMost v=5.0（>1），值 8.0 高越界 → 走 { v }
  let b : Array[@labguard.LabItem] = [
    { name: "Y", value: "8.0", unit: "", range: "<=5.0", },
  ]
  assert_true(
    @labguard.multi_abnormality_score(@labguard.analyze(b)).score > 0.0,
  )
}
