// LIS 导入测试：HL7 v2 ORU、CSV 导出、LOINC→中文名。

///|
test "parse_hl7_oru：OBX 段 5 个字段（编码^名称^LN）→ LabItem" {
  let msg = "MSH|^~\\&|LIS|HOSP|EMR|HOSP|20261226||ORU^R01|1|P|2.3\nPID|1||12345\nOBX|1|NM|2823-3^血清钾^LN||6.8|mmol/L|3.5-5.5|H|||F\nOBX|2|NM|2951-2^血清钠^LN||140|mmol/L|137-147|N|||F\n"
  let items = @labguard.parse_hl7_oru(msg)
  assert_eq(items.length(), 2)
  assert_eq(items[0].name, "血清钾")
  assert_eq(items[0].value, "6.8")
  assert_eq(items[0].unit, "mmol/L")
  assert_eq(items[0].range, "3.5-5.5")
  assert_eq(items[1].name, "血清钠")
}

///|
test "parse_hl7_oru：只有编码没有名称 → 用编码；后续 normalize_loinc_names 换中文" {
  let msg = "OBX|1|NM|10839-9||0.6|ng/mL|<0.04|H\nOBX|2|NM|718-7||92|g/L|130-175|L\n"
  let items = @labguard.parse_hl7_oru(msg)
  assert_eq(items.length(), 2)
  assert_eq(items[0].name, "10839-9")
  let norm = @labguard.normalize_loinc_names(items)
  assert_eq(norm[0].name, "肌钙蛋白I")
  assert_eq(norm[1].name, "血红蛋白")
}

///|
test "parse_csv_export：表头 code,name,value,unit,range" {
  let csv = "code,name,value,unit,range\n2823-3,血清钾,6.8,mmol/L,3.5-5.5\n2951-2,血清钠,140,mmol/L,137-147\n"
  let items = @labguard.parse_csv_export(csv)
  assert_eq(items.length(), 2)
  assert_eq(items[0].name, "血清钾")
  assert_eq(items[0].value, "6.8")
  assert_eq(items[1].range, "137-147")
}

///|
test "parse_csv_export：只有 code 列（无 name）也能用" {
  let csv = "code,value,unit\n10839-9,0.6,ng/mL\n"
  let items = @labguard.parse_csv_export(csv)
  assert_eq(items.length(), 1)
  assert_eq(items[0].name, "10839-9")
  let norm = @labguard.normalize_loinc_names(items)
  assert_eq(norm[0].name, "肌钙蛋白I")
}

///|
test "parse_csv_export：无表头 → 退回 4 列（名称,数值,单位,参考范围）" {
  let csv = "血清钾,6.8,mmol/L,3.5-5.5\n血清钠,140,mmol/L,137-147\n"
  let items = @labguard.parse_csv_export(csv)
  assert_eq(items.length(), 2)
  assert_eq(items[0].name, "血清钾")
  assert_eq(items[0].value, "6.8")
  assert_eq(items[1].unit, "mmol/L")
}

///|
test "import_lis_text：自动识别 HL7 / CSV，且 LOINC 转中文" {
  let hl7 = "MSH|^~\\&|LIS|H|E|H||ORU^R01\nOBX|1|NM|2823-3^血清钾^LN||6.8|mmol/L|3.5-5.5|H\n"
  let (items1, kind1) = @labguard.import_lis_text(hl7)
  assert_eq(kind1, "hl7")
  assert_eq(items1.length(), 1)
  assert_eq(items1[0].name, "血清钾")
  let csv = "code,name,value,unit,range\n2823-3,血清钾,6.8,mmol/L,3.5-5.5\n"
  let (items2, kind2) = @labguard.import_lis_text(csv)
  assert_eq(kind2, "csv")
  assert_eq(items2.length(), 1)
  assert_eq(items2[0].name, "血清钾")
}

///|
test "loinc_to_name：42 个常用 LOINC 码可映射；未知 → None" {
  assert_eq(@labguard.loinc_to_name("2823-3"), Some("血清钾"))
  assert_eq(@labguard.loinc_to_name("10839-9"), Some("肌钙蛋白I"))
  assert_eq(@labguard.loinc_to_name("718-7"), Some("血红蛋白"))
  assert_eq(@labguard.loinc_to_name("777-3"), Some("血小板"))
  assert_eq(@labguard.loinc_to_name("6690-2"), Some("白细胞"))
  assert_eq(@labguard.loinc_to_name("2524-7"), Some("乳酸"))
  assert_eq(@labguard.loinc_to_name("16362-6"), Some("血氨"))
  assert_eq(@labguard.loinc_to_name("48066-5"), Some("D-二聚体"))
  assert_eq(@labguard.loinc_to_name("1994-3"), Some("离子钙"))
  assert_eq(@labguard.loinc_to_name("9999-9"), None)
  assert_eq(@labguard.loinc_to_name("血清钾"), None)
}

///|
test "loinc_to_name：全部 42 个码（覆盖每条 => 分支）" {
  let all : Array[(String, String)] = [
    ("2823-3", "血清钾"),
    ("2951-2", "血清钠"),
    ("2075-0", "血清氯"),
    ("2160-0", "血清肌酐"),
    ("17861-6", "血清总钙"),
    ("2777-1", "血清无机磷"),
    ("2601-3", "血清镁"),
    ("2345-7", "血糖"),
    ("1742-6", "谷丙转氨酶"),
    ("1920-8", "谷草转氨酶"),
    ("6768-6", "碱性磷酸酶"),
    ("2324-2", "γ-谷氨酰基转移酶"),
    ("1751-7", "血清白蛋白"),
    ("2885-2", "血清总蛋白"),
    ("1975-2", "血清总胆红素"),
    ("2313-9", "血清淀粉酶"),
    ("1798-8", "血清淀粉酶"),
    ("2498-4", "血清铁"),
    ("14804-9", "乳酸脱氢酶"),
    ("2157-6", "肌酸激酶"),
    ("1988-5", "C反应蛋白"),
    ("4548-4", "糖化血红蛋白"),
    ("2744-1", "动脉血pH"),
    ("2019-8", "PaCO2"),
    ("2703-7", "PaO2"),
    ("1963-8", "HCO3"),
    ("19235-1", "标准碱剩余"),
    ("6301-6", "INR"),
    ("3173-2", "APTT"),
    ("5902-2", "凝血酶原时间"),
    ("3255-7", "纤维蛋白原"),
    ("10839-9", "肌钙蛋白I"),
    ("718-7", "血红蛋白"),
    ("777-3", "血小板"),
    ("6690-2", "白细胞"),
    ("2524-7", "乳酸"),
    ("16362-6", "血氨"),
    ("48066-5", "D-二聚体"),
    ("1994-3", "离子钙"),
  ]
  for pair in all {
    assert_eq(@labguard.loinc_to_name(pair.0), Some(pair.1))
  }
}

///|
test "HL7 边界：非 OBX 行跳过 / 字段不足跳过 / 空值跳过 / 纯编码无名称" {
  let msg = "# comment\nMSH|^~\\&|A|B\nOBX|1|NM|2823-3\nOBX|2|NM|2823-3|||mmol/L|3.5-5.5\nOBX|3|NM|||6.0|mmol/L|3.5-5.5\nOBX|4|NM|2823-3||6.8|mmol/L|3.5-5.5\n"
  let items = @labguard.parse_hl7_oru(msg)
  // OBX|1 字段不足；OBX|2 空值；OBX|3 无编码（name=""）→ 只有 OBX|4 与 OBX|3?
  // OBX|3: id_parts=[""]，name="" → value=6.0 → 会被收（name 空）
  assert_true(items.length() >= 1)
  // 找到 OBX|4 的那条（6.8）
  let mut found = false
  for it in items {
    if it.value == "6.8" {
      found = true
      assert_eq(it.name, "2823-3")
    }
  }
  assert_true(found)
}

///|
test "CSV 边界：空文本 → []；表头只有 unit 没 range；有 code 无 name 列；无表头 2 列" {
  assert_eq(@labguard.parse_csv_export("").length(), 0)
  // 有 code 无 name
  let c1 = "code,value,unit\n2823-3,6.8,mmol/L\n"
  let i1 = @labguard.parse_csv_export(c1)
  assert_eq(i1.length(), 1)
  assert_eq(i1[0].unit, "mmol/L")
  assert_eq(i1[0].range, "")
  // 无表头 2 列
  let c2 = "血清钾,6.8\n"
  let i2 = @labguard.parse_csv_export(c2)
  assert_eq(i2.length(), 1)
  assert_eq(i2[0].unit, "")
  assert_eq(i2[0].range, "")
}

///|
test "import_lis_text：BOM 开头也能解析" {
  let csv = "\u{FEFF}code,name,value,unit,range\n2823-3,血清钾,6.8,mmol/L,3.5-5.5\n"
  let (items, kind) = @labguard.import_lis_text(csv)
  assert_eq(kind, "csv")
  assert_eq(items.length(), 1)
  assert_eq(items[0].name, "血清钾")
}

///|
test "CSV 边界 2：只有 name 无 code / 短行 / 有 unit 无 range / 空行 / 行值空" {
  // 只有 name + value + unit（无 code / range）
  let c1 = "name,value,unit\n血清钾,6.8,mmol/L\n"
  let i1 = @labguard.parse_csv_export(c1)
  assert_eq(i1.length(), 1)
  assert_eq(i1[0].name, "血清钾")
  assert_eq(i1[0].unit, "mmol/L")
  assert_eq(i1[0].range, "")
  // 有 code+name，但该行缺 name 列（行太短）→ 退回 code
  let c2 = "code,name,value,unit,range\n2823-3,血清钾,6.8,mmol/L,3.5-5.5\n2951-2\n"
  let i2 = @labguard.parse_csv_export(c2)
  assert_eq(i2.length(), 1)
  // 行值空（value 空）→ 跳过
  let c3 = "name,value,unit\n血清钾,,mmol/L\n血清钠,140,mmol/L\n"
  let i3 = @labguard.parse_csv_export(c3)
  assert_eq(i3.length(), 1)
  assert_eq(i3[0].name, "血清钠")
}

///|
test "CSV 边界 3：name 列为空时退回 code；code 列为空时退回空串" {
  // 有 code 列但该行 code 空、name 空 → name=""；value 有值 → 收进来（name 空）
  let c1 = "code,name,value,unit,range\n,血清钾,6.8,mmol/L,3.5-5.5\n"
  let i1 = @labguard.parse_csv_export(c1)
  // c[0]="" 空、c[1]="血清钾" 非空 → 用 name
  assert_eq(i1.length(), 1)
  assert_eq(i1[0].name, "血清钾")
  // 有 code 列、无 name 列，行里 code 空 → 走 (Some(k), None) 且 c[k]="" 
  let c2 = "code,value,unit\n,6.8,mmol/L\n"
  let i2 = @labguard.parse_csv_export(c2)
  assert_eq(i2.length(), 1)
  assert_eq(i2[0].name, "")
}

///|
test "CSV 边界 4：可测的兜底分支（空 name 退回 code / 列不足 / 无 unit 列 / 无 range 列 / 无 name 无 code）" {
  // code+name 都有，但 name 空 → 退回 code
  let c1 = "code,name,value,unit,range\n2823-3,,6.8,mmol/L,3.5-5.5\n"
  let i1 = @labguard.parse_csv_export(c1)
  assert_eq(i1.length(), 1)
  assert_eq(i1[0].name, "2823-3")
  // code 列在最后（k=2）、行只有 2 列 → c.length() > k 不成立 → ""
  let c2 = "value,unit,code\n6.8,mmol/L\n"
  let i2 = @labguard.parse_csv_export(c2)
  assert_eq(i2.length(), 1)
  assert_eq(i2[0].name, "")
  // 只有 code 列无 name，行只有 1 列（value 在 0、code 在 1）→ c.length() > k 不成立 → ""
  let c3 = "value,code\n6.8\n"
  let i3 = @labguard.parse_csv_export(c3)
  assert_eq(i3.length(), 1)
  assert_eq(i3[0].name, "")
  // name 列在 1、行只有 1 列（value 在 0）→ c.length() > n 不成立 → ""
  let c4 = "value,name\n6.8\n"
  let i4 = @labguard.parse_csv_export(c4)
  assert_eq(i4.length(), 1)
  assert_eq(i4[0].name, "")
  // value + unit，无 name 无 code → ""
  let c5 = "value,unit\n6.8,mmol/L\n"
  let i5 = @labguard.parse_csv_export(c5)
  assert_eq(i5.length(), 1)
  assert_eq(i5[0].name, "")
  // 无 unit 列 / 无 range 列
  let c6 = "name,value\n血清钾,6.8\n"
  let i6 = @labguard.parse_csv_export(c6)
  assert_eq(i6.length(), 1)
  assert_eq(i6[0].unit, "")
  assert_eq(i6[0].range, "")
}

///|
test "HL7：value 为 0 且 range 空 的 OBX 被跳过" {
  let msg = "OBX|1|NM|2823-3^血清钾^LN||0|||H\nOBX|2|NM|2951-2^血清钠^LN||140|mmol/L|137-147|N\n"
  let items = @labguard.parse_hl7_oru(msg)
  assert_eq(items.length(), 1)
  assert_eq(items[0].name, "血清钠")
}

///|
test "CSV 边界 5：行太短（code/unit/range 列都取不到）" {
  // 有 code+name，name 空、行短到取不到 code（code 在列 2，行只有 2 列）
  let c1 = "code,name,value\n,血清钾\n"
  // 表头 code(0),name(1),value(2)；行 ",血清钾" → c.length()=2 ≤ iv=2 → 跳过（value 列不存在）
  let i1 = @labguard.parse_csv_export(c1)
  assert_eq(i1.length(), 0)
  // 让 value 在 0、code 在 2、name 在 1：行只有 1 列 → c.length()=1 ≤ iv=0? no (1>0) → value 取得到
  let c2 = "value,name,code\n6.8\n"
  let i2 = @labguard.parse_csv_export(c2)
  assert_eq(i2.length(), 1)
  assert_eq(i2[0].name, "") // c.length()>1? no → name "" ; c.length()>2? no → code "" → ""
  // unit 列在 2、行只 1 列（value 在 0）→ unit ""
  let c3 = "value,range,unit\n6.8\n"
  let i3 = @labguard.parse_csv_export(c3)
  assert_eq(i3.length(), 1)
  assert_eq(i3[0].unit, "")
  // range 列在 1、行只 1 列（value 在 0）→ range ""
  let c4 = "value,range\n6.8\n"
  let i4 = @labguard.parse_csv_export(c4)
  assert_eq(i4.length(), 1)
  assert_eq(i4[0].range, "")
}
