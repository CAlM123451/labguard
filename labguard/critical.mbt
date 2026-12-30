// 危急值规则表与判定：名称匹配 → 单位换算 → 阈值判断 → 命中原因。

///|
/// 危急值规则：标识、中文名、阈值描述、以及该规则在标准单位下的判断函数。
priv struct CriticalRule {
  id : String
  label : String
  desc : String
  source : String
  matches : (String) -> Bool
  check : (Double, LabItem) -> String?
}

///|
/// 检验项目名称归一化：去空白、转小写，便于匹配 `血钾` / `K+` / `k` 等写法。
fn name_key(raw : String) -> String {
  // 全角 → 半角（`ＡＬＴ` → `alt`、`ｐＨ` → `ph`），再去空白、转小写
  let t = to_halfwidth(raw.trim().to_owned())
  let sb = StringBuilder()
  for ch in t {
    if ch != ' ' && ch != '\t' && ch != '\n' && ch != '\r' && ch != '　' {
      sb.write_char(ch)
    }
  }
  sb.to_string().to_lower()
}

///|
/// 比值指标守卫：名称里含 `/`（如 乳酸/丙酮酸、AST/ALT、白蛋白/球蛋白、葡萄糖/胰岛素）
/// 或全角/中文冒号（`乳酸：丙酮酸`、`白蛋白：球蛋白`），或名称以「比」结尾且不是「百分比」
/// （`白球比`、`白蛋白球蛋白比`）表示「两个项目之比」，不是单项浓度，不能套用任何单项的危急值阈值。
/// 宁可不判（返回未命中），也不要把比值错报成危急值。
/// 注意：「中性粒细胞百分比」是百分数不是比值，不能按「比」排除（它本身也不在规则表里）。
fn is_ratio_name(key : String) -> Bool {
  let ratio_suffix = key.length() >= 2 &&
    key.has_suffix("比") &&
    !key.contains("百分比")
  key.contains("/") || key.contains(":") || key.contains("：") || ratio_suffix
}

///|
/// 取参考范围的可解析上限（区间取 high，上限型取值；下限型没有上限）。
fn upper_limit_of_raw(range_raw : String) -> Double? {
  match parse_range(range_raw) {
    Some(Between(_, high)) => Some(high)
    Some(AtMost(v, _)) => Some(v)
    _ => None
  }
}

///|
/// 十二条常用危急值规则（阈值来自国内常用危急值报告制度，详见 README「规则与依据」）。
/// 前 8 条为基础项目；后 4 条为动脉血气（pH / PaCO2 / PaO2）与血钙（见 Issue #2）。
fn critical_rules() -> Array[CriticalRule] {
  [
    {
      id: "potassium",
      source: "《重庆市临床检验危急值管理共识》(2018) 参考表：≤2.8 或 ≥6.0 mmol/L；本院可本地化",
      label: "血钾",
      desc: "<3.0 或 >6.0 mmol/L",
      matches: fn(key) {
        !key.contains("尿") &&
        (
          key.contains("血钾") ||
          key.contains("血清钾") ||
          key == "钾" ||
          key == "钾离子" ||
          key == "k" ||
          key == "k+"
        )
      },
      check: fn(val, _) {
        if val < 3.0 {
          Some("低于 3.0 mmol/L")
        } else if val > 6.0 {
          Some("高于 6.0 mmol/L")
        } else {
          None
        }
      },
    },
    {
      id: "sodium",
      source: "《重庆市临床检验危急值管理共识》(2018) 参考表：≤120 或 ≥160 mmol/L",
      label: "血钠",
      desc: "<120 或 >160 mmol/L",
      matches: fn(key) {
        !key.contains("尿") &&
        (
          key.contains("血钠") ||
          key.contains("血清钠") ||
          key == "钠" ||
          key == "钠离子" ||
          key == "na" ||
          key == "na+"
        )
      },
      check: fn(val, _) {
        if val < 120.0 {
          Some("低于 120 mmol/L")
        } else if val > 160.0 {
          Some("高于 160 mmol/L")
        } else {
          None
        }
      },
    },
    {
      id: "glucose",
      source: "《重庆市临床检验危急值管理共识》(2018) 参考表：≤2.5 或 ≥25 mmol/L（新生儿 <2.2）",
      label: "血糖",
      desc: "<2.8 或 >22.2 mmol/L",
      matches: fn(key) {
        // 排除尿检（尿葡萄糖/尿糖）、脑脊液葡萄糖、以及葡萄糖-6-磷酸脱氢酶（G6PD，酶学指标）
        if key.contains("尿") ||
          key.contains("脑脊液") ||
          key.contains("脱氢酶") {
          return false
        }
        key.contains("血糖") ||
        key.contains("葡萄糖") ||
        key == "glu" ||
        key == "bg"
      },
      check: fn(val, _) {
        if val < 2.8 {
          Some("低于 2.8 mmol/L")
        } else if val > 22.2 {
          Some("高于 22.2 mmol/L")
        } else {
          None
        }
      },
    },
    {
      id: "troponin",
      source: "超参考上限 5 倍以上（本库约定；需可解析参考上限）",
      label: "肌钙蛋白",
      desc: "超参考上限 5 倍以上",
      matches: fn(key) {
        // 肌钙蛋白 I 与 T 都是心肌标志物；本规则「超参考上限 5 倍」对两者同样适用
        // （阈值依赖各自参考上限，由 check 里的 upper_limit_of_raw 处理）。
        // 注意 name_key 只做「去空白 + 转小写」，连字符保留：hs-cTnI → hs-ctni，
        // 所以带连字符的写法必须逐个列出（不能只写 hsctni）。
        key.contains("肌钙蛋白i") ||
        key.contains("肌钙蛋白t") ||
        // 通用写法（不带 I/T 分型）：「肌钙蛋白」「高敏肌钙蛋白」「心肌肌钙蛋白」等
        key.contains("肌钙蛋白") ||
        key == "tni" ||
        key == "ctni" ||
        key == "hstni" ||
        key == "hsctni" ||
        key == "hs-ctni" ||
        key == "hs-tni" ||
        key == "c-tni" ||
        key == "tn-i" ||
        key == "tnt" ||
        key == "ctnt" ||
        key == "hstnt" ||
        key == "hsctnt" ||
        key == "hs-ctnt" ||
        key == "hs-tnt" ||
        key == "c-tnt" ||
        key == "tn-t"
      },
      check: fn(val, item) {
        // 缺参考上限的情况已由 assess_critical 前置处理（返回 verify），此处只需按上限判定；
        // 用 unwrap_or(0.0) 把「可能缺失」压成 0（不满足 upper>0 → 不命中），不再有第二个不可达分支。
        let upper = upper_limit_of_raw(item.range).unwrap_or(0.0)
        if upper > 0.0 && val >= upper * 5.0 {
          Some("超参考上限 " + format_number(val / upper) + " 倍")
        } else {
          None
        }
      },
    },
    {
      id: "inr",
      source: "《重庆市临床检验危急值管理共识》(2018) 参考表：≥4.0（ACCP8 出血风险）",
      label: "INR",
      desc: ">3.0",
      matches: fn(key) {
        key.contains("inr") || key.contains("国际标准化比值")
      },
      check: fn(val, _) { if val > 3.0 { Some("高于 3.0") } else { None } },
    },
    {
      id: "hemoglobin",
      source: "《重庆市临床检验危急值管理共识》(2018) 参考表：成人 ≤50 或 ≥200 g/L",
      label: "血红蛋白",
      desc: "<60 g/L",
      matches: fn(key) {
        // 排除 糖化血红蛋白 / 血红蛋白F / 血红蛋白A1c/A2 / HbH / 平均红细胞血红蛋白（MCH）
        // / 胎儿血红蛋白 / 碳氧(高铁/硫化)血红蛋白 / 血红蛋白电泳 / 尿血红蛋白 / 粪便隐血：
        // 这些都不是「血红蛋白浓度」，按血红蛋白危急值阈值判会误报「需核实」。
        if key.contains("糖化") ||
          key.contains("血红蛋白f") ||
          key.contains("血红蛋白a1c") ||
          key.contains("血红蛋白a2") ||
          key.contains("血红蛋白h") ||
          key.contains("平均红细胞") ||
          key.contains("红细胞平均") ||
          key.contains("平均血红蛋白") ||
          key.contains("胎儿") ||
          key.contains("碳氧") ||
          key.contains("高铁") ||
          key.contains("硫化") ||
          key.contains("电泳") ||
          key.contains("粪便") ||
          key.contains("大便") ||
          key.contains("痰") ||
          key.contains("游离血红蛋白") ||
          key.contains("尿") {
          return false
        }
        key.contains("血红蛋白") || key == "hgb" || key == "hb"
      },
      check: fn(val, _) {
        if val < 60.0 {
          Some("低于 60 g/L")
        } else {
          None
        }
      },
    },
    {
      id: "platelet",
      source: "《重庆市临床检验危急值管理共识》(2018) 参考表：≤20×10⁹/L 或 ≥1000×10⁹/L",
      label: "血小板",
      desc: "<30×10⁹/L",
      matches: fn(key) {
        // 排除 MPV/PDW/血小板压积/大血小板比率/网织血小板/血小板生成素/抗体/聚集率/功能：
        // 这些都不是外周血小板计数（本规则阈值针对计数）。
        if key.contains("压积") ||
          key.contains("分布") ||
          key.contains("平均") ||
          key.contains("比率") ||
          key.contains("体积") ||
          key.contains("生成素") ||
          key.contains("网织") ||
          key.contains("抗体") ||
          key.contains("聚集") ||
          key.contains("功能") ||
          key.contains("大血小板") ||
          key.contains("粪便") ||
          key.contains("大便") ||
          key.contains("痰") ||
          key.contains("尿") {
          return false
        }
        key.contains("血小板") || key == "plt"
      },
      check: fn(val, _) {
        if val < 30.0 {
          Some("低于 30×10⁹/L")
        } else {
          None
        }
      },
    },
    {
      id: "creatinine",
      source: "常用机构参考：>707 μmol/L（DB11/T 3024-2020 列为「建议」项目，需本院自定）",
      label: "肌酐",
      desc: ">707 μmol/L",
      matches: fn(key) {
        if key.contains("清除率") || key.contains("尿") {
          return false
        }
        key.contains("肌酐") || key == "crea" || key == "cr" || key == "scr"
      },
      check: fn(val, _) {
        if val > 707.0 {
          Some("高于 707 μmol/L")
        } else {
          None
        }
      },
    },
    {
      id: "ph",
      source: "《重庆市临床检验危急值管理共识》(2018) 参考表：≤7.20 或 ≥7.55（本库取 >7.60 更保守）",
      label: "动脉血气 pH",
      desc: "<7.20 或 >7.60",
      matches: fn(key) {
        // 排除尿 pH（尿常规酸碱度）
        if key.contains("尿") {
          return false
        }
        key == "ph" ||
        key == "ph值" ||
        key == "酸碱度" ||
        key.contains("血气ph") ||
        key.contains("动脉血ph") ||
        key.contains("血气酸碱度") ||
        key.contains("动脉血酸碱度")
      },
      check: fn(val, _) {
        if val < 7.20 {
          Some("低于 7.20（酸血症）")
        } else if val > 7.60 {
          Some("高于 7.60（碱血症）")
        } else {
          None
        }
      },
    },
    {
      id: "paco2",
      source: "常用危急值参考：<20 或 >70 mmHg",
      label: "PaCO2（二氧化碳分压）",
      desc: "<20 或 >70 mmHg",
      matches: fn(key) {
        // 排除尿、呼末（EtCO2）、经皮（TcPCO2）——都不是动脉血 PaCO2
        if key.contains("尿") ||
          key.contains("呼末") ||
          key.contains("etco2") ||
          key.contains("经皮") ||
          key.contains("tcpco2") {
          return false
        }
        key == "paco2" || key == "pco2" || key.contains("二氧化碳分压")
      },
      check: fn(val, _) {
        if val < 20.0 {
          Some("低于 20 mmHg")
        } else if val > 70.0 {
          Some("高于 70 mmHg")
        } else {
          None
        }
      },
    },
    {
      id: "pao2",
      source: "常用危急值参考：<40 mmHg",
      label: "PaO2（氧分压）",
      desc: "<40 mmHg",
      matches: fn(key) {
        // 排除尿、肺泡（A-a 梯度相关）、经皮（TcPO2）——都不是动脉血 PaO2
        if key.contains("尿") ||
          key.contains("肺泡") ||
          key.contains("经皮") ||
          key.contains("tcpo2") {
          return false
        }
        key == "pao2" || key == "po2" || key.contains("氧分压")
      },
      check: fn(val, _) {
        if val < 40.0 {
          Some("低于 40 mmHg")
        } else {
          None
        }
      },
    },
    {
      id: "calcium",
      source: "《重庆市临床检验危急值管理共识》(2018) 参考表：≤1.5 或 ≥3.4 mmol/L（本库取 >3.5 更保守）",
      label: "血钙",
      desc: "<1.5 或 >3.5 mmol/L",
      matches: fn(key) {
        if key.contains("尿") ||
          key.contains("离子") ||
          key.contains("游离") {
          return false
        }
        key.contains("血钙") ||
        key.contains("血清钙") ||
        key == "钙" ||
        key == "ca" ||
        key == "ca2+" ||
        key.contains("总钙") ||
        key == "serum calcium"
      },
      check: fn(val, _) {
        if val < 1.5 {
          Some("低于 1.5 mmol/L")
        } else if val > 3.5 {
          Some("高于 3.5 mmol/L")
        } else {
          None
        }
      },
    },
    {
      id: "lactate",
      source: "《重庆市临床检验危急值管理共识》(2018)/常用参考：>4.0 mmol/L（乳酸酸中毒）",
      label: "乳酸",
      desc: ">4.0 mmol/L",
      matches: fn(key) {
        // 排除「乳酸脱氢酶」(LDH)——它含「乳酸」但不该按乳酸规则判（LDH 有自己的语义）；
        // 排除「尿乳酸」（尿液排泄量，不是血乳酸危急值）
        if key.contains("脱氢酶") ||
          key.contains("ldh") ||
          key.contains("比值") ||
          key.contains("丙酮酸") ||
          key.contains("尿") {
          return false
        }
        key.contains("乳酸") || key == "lac" || key == "lactate"
      },
      check: fn(val, _) {
        if val > 4.0 {
          Some("高于 4.0 mmol/L")
        } else {
          None
        }
      },
    },
    {
      id: "ammonia",
      source: "常用危急值参考：>100 μmol/L（肝性脑病风险）",
      label: "血氨",
      desc: ">100 μmol/L",
      matches: fn(key) {
        if key.contains("尿") {
          return false
        }
        key.contains("血氨") ||
        key.contains("血清氨") ||
        key == "氨" ||
        key == "nh3" ||
        key == "ammonia"
      },
      check: fn(val, _) {
        if val > 100.0 {
          Some("高于 100 μmol/L")
        } else {
          None
        }
      },
    },
    {
      id: "bilirubin",
      source: "《重庆市临床检验危急值管理共识》(2018) 参考表：婴儿总胆红素 ≥342 μmol/L",
      label: "总胆红素",
      desc: ">342 μmol/L（婴儿）",
      matches: fn(key) {
        if key.contains("尿") ||
          key.contains("直接") ||
          key.contains("结合") {
          return false
        }
        key.contains("总胆红素") ||
        key == "tbil" ||
        key == "bil" ||
        key == "tbili"
      },
      check: fn(val, _) {
        if val > 342.0 {
          Some("高于 342 μmol/L（婴儿）")
        } else {
          None
        }
      },
    },
    {
      id: "ck",
      source: "常用危急值参考：>1000 U/L（横纹肌溶解/心肌损伤风险）",
      label: "肌酸激酶",
      desc: ">1000 U/L",
      matches: fn(key) {
        if key.contains("同工酶") || key.contains("mb") {
          return false
        }
        key.contains("肌酸激酶") || key == "ck" || key == "cpk"
      },
      check: fn(val, _) {
        if val > 1000.0 {
          Some("高于 1000 U/L")
        } else {
          None
        }
      },
    },
    {
      id: "amylase",
      source: "DB11/T 3024-2020 列为「建议」项目；常用参考：>1000 U/L 或 >正常上限 3 倍",
      label: "淀粉酶",
      desc: ">1000 U/L",
      matches: fn(key) {
        if key.contains("尿") {
          return false
        }
        key.contains("淀粉酶") || key == "amy" || key == "amylase"
      },
      check: fn(val, _) {
        if val > 1000.0 {
          Some("高于 1000 U/L")
        } else {
          None
        }
      },
    },
    {
      id: "d_dimer",
      source: "常用危急值参考：>10 mg/L FEU（肺栓塞/深静脉血栓风险）",
      label: "D-二聚体",
      desc: ">10 mg/L FEU",
      matches: fn(key) {
        key.contains("d-二聚体") ||
        key.contains("d二聚体") ||
        key == "ddimer" ||
        key == "d-dimer"
      },
      check: fn(val, _) {
        if val > 10.0 {
          Some("高于 10 mg/L FEU")
        } else {
          None
        }
      },
    },
    {
      id: "fibrinogen",
      source: "《重庆市临床检验危急值管理共识》(2018) 参考表：纤维蛋白原 ≤0.8 g/L",
      label: "纤维蛋白原",
      desc: "<0.8 g/L",
      matches: fn(key) {
        // 排除「纤维蛋白原降解产物」(FDP)：不是纤维蛋白原本身（其危急值语义不同）
        if key.contains("降解产物") || key.contains("fdp") {
          return false
        }
        key.contains("纤维蛋白原") || key == "fib" || key == "fibrinogen"
      },
      check: fn(val, _) {
        if val < 0.8 {
          Some("低于 0.8 g/L")
        } else {
          None
        }
      },
    },
    {
      id: "wbc",
      source: "《重庆市临床检验危急值管理共识》(2018) 参考表：≤2.0 或 ≥30×10⁹/L",
      label: "白细胞",
      desc: "<2.0 或 >30×10⁹/L",
      matches: fn(key) {
        // 排除「白细胞介素」(细胞因子)、尿白细胞、脑脊液白细胞、粪便/痰白细胞（都不是外周血 WBC）
        if key.contains("介素") ||
          key.contains("酯酶") ||
          key.contains("分类") ||
          key.contains("粪便") ||
          key.contains("大便") ||
          key.contains("痰") ||
          key.contains("尿") ||
          key.contains("脑脊液") {
          return false
        }
        key.contains("白细胞") || key == "wbc"
      },
      check: fn(val, _) {
        if val < 2.0 {
          Some("低于 2.0×10⁹/L")
        } else if val > 30.0 {
          Some("高于 30×10⁹/L")
        } else {
          None
        }
      },
    },
    {
      id: "aptt",
      source: "《重庆市临床检验危急值管理共识》(2018) 参考表：APTT ≥150 s",
      label: "APTT",
      desc: ">150 s",
      matches: fn(key) {
        key == "aptt" ||
        key.contains("活化部分凝血活酶时间") ||
        key.contains("部分凝血活酶时间")
      },
      check: fn(val, _) {
        if val > 150.0 {
          Some("高于 150 s")
        } else {
          None
        }
      },
    },
    {
      id: "ionized_calcium",
      source: "OHSU 实验室危急值：Measured ICA ≤0.75 或 ≥1.62 mmol/L；台中医师离子钙警示值 ≤0.75 / ≥1.65 mmol/L（本库取 ≤0.75 / ≥1.65）",
      label: "离子钙（游离钙）",
      desc: "≤0.75 或 ≥1.65 mmol/L",
      matches: fn(key) {
        key.contains("游离钙") ||
        key.contains("离子钙") ||
        key == "ica" ||
        key == "ionized calcium" ||
        key == "free calcium"
      },
      check: fn(val, _) {
        if val <= 0.75 {
          Some("≤0.75 mmol/L")
        } else if val >= 1.65 {
          Some("≥1.65 mmol/L")
        } else {
          None
        }
      },
    },
    {
      id: "bicarbonate",
      source: "三甲妇幼保健院《检验科危急值速查表》：二氧化碳结合力（CO2）≤10.0 或 ≥35.0 mmol/L（本库按 HCO3⁻ 同阈值）",
      label: "碳酸氢盐 HCO3⁻",
      desc: "≤10.0 或 ≥35.0 mmol/L",
      matches: fn(key) {
        if key.contains("尿") {
          return false
        }
        key.contains("hco3") ||
        key.contains("碳酸氢") ||
        key.contains("二氧化碳结合力") ||
        key == "co2cp" ||
        key.contains("co2-cp")
      },
      check: fn(val, _) {
        if val <= 10.0 {
          Some("≤10.0 mmol/L")
        } else if val >= 35.0 {
          Some("≥35.0 mmol/L")
        } else {
          None
        }
      },
    },
    {
      id: "chloride",
      source: "三甲妇幼保健院《检验科危急值速查表》：血氯 ≤80 或 ≥120 mmol/L",
      label: "血氯",
      desc: "≤80 或 ≥120 mmol/L",
      matches: fn(key) {
        !key.contains("尿") &&
        (
          key.contains("血氯") ||
          key.contains("血清氯") ||
          key == "氯" ||
          key == "氯离子" ||
          key == "cl" ||
          key == "cl-"
        )
      },
      check: fn(val, _) {
        if val <= 80.0 {
          Some("≤80 mmol/L")
        } else if val >= 120.0 {
          Some("≥120 mmol/L")
        } else {
          None
        }
      },
    },
    {
      id: "magnesium",
      source: "三甲妇幼保健院《检验科危急值速查表》：血镁（产科）≤0.4 或 ≥3.0 mmol/L",
      label: "血镁",
      desc: "≤0.4 或 ≥3.0 mmol/L",
      matches: fn(key) {
        !key.contains("尿") &&
        (
          key.contains("血镁") ||
          key.contains("血清镁") ||
          key == "镁" ||
          key == "镁离子" ||
          key == "mg" ||
          key == "mg2+"
        )
      },
      check: fn(val, _) {
        if val <= 0.4 {
          Some("≤0.4 mmol/L")
        } else if val >= 3.0 {
          Some("≥3.0 mmol/L")
        } else {
          None
        }
      },
    },
    {
      id: "alt",
      source: "《2023 检验科危急值速查表》（好医师/论坛报汇总）：谷丙转氨酶 ALT ≥1000 U/L",
      label: "谷丙转氨酶",
      desc: "≥1000 U/L",
      matches: fn(key) {
        // 排除尿检与「谷丙/谷草比值（De Ritis）」类比值写法（含 / 或「比值」）
        if key.contains("尿") || key.contains("比值") {
          return false
        }
        key.contains("谷丙转氨酶") ||
        key.contains("丙氨酸氨基转移酶") ||
        key == "alt" ||
        key == "gpt"
      },
      check: fn(val, _) {
        if val >= 1000.0 {
          Some("≥1000 U/L")
        } else {
          None
        }
      },
    },
    {
      id: "ast",
      source: "《2023 检验科危急值速查表》：谷草转氨酶 AST ≥1000 U/L",
      label: "谷草转氨酶",
      desc: "≥1000 U/L",
      matches: fn(key) {
        // 与 ALT 对齐：排除尿检（尿谷草转氨酶）与「谷草/谷丙比值」类名称
        if key.contains("尿") || key.contains("比值") {
          return false
        }
        key.contains("谷草转氨酶") ||
        key.contains("天门冬氨酸氨基转移酶") ||
        key.contains("天冬氨酸氨基转移酶") ||
        key == "ast" ||
        key == "got"
      },
      check: fn(val, _) {
        if val >= 1000.0 {
          Some("≥1000 U/L")
        } else {
          None
        }
      },
    },
    {
      id: "procalcitonin",
      source: "《2023 检验科危急值速查表》：降钙素原 PCT ≥10 ng/mL（新生儿除外）",
      label: "降钙素原",
      desc: "≥10 ng/mL",
      matches: fn(key) {
        key.contains("降钙素原") || key == "pct" || key == "procalcitonin"
      },
      check: fn(val, _) { if val >= 10.0 { Some("≥10 ng/mL") } else { None } },
    },
    {
      id: "nt_probnp",
      source: "《2023 检验科危急值速查表》：NT-proBNP ≥1000 pg/mL（心衰风险）",
      label: "NT-proBNP",
      desc: "≥1000 pg/mL",
      matches: fn(key) {
        // 只认 NT-proBNP（含「N端/N末端 / 氨基末端」写法）；BNP / 脑钠肽（不带 NT-pro）不是同一项目，
        // 阈值不同，不能套用本规则。
        if key.contains("nt-probnp") ||
          key.contains("ntprobnp") ||
          key.contains("probnp") ||
          key.contains("n端脑利肽") ||
          key.contains("n末端脑利肽") ||
          key.contains("n端脑钠肽") ||
          key.contains("n末端脑钠肽") ||
          key.contains("氨基末端脑钠肽") ||
          key.contains("氨基末端脑利钠肽") ||
          key.contains("n末端脑利钠肽") ||
          key.contains("n端脑利钠肽") {
          return true
        }
        false
      },
      check: fn(val, _) {
        if val >= 1000.0 {
          Some("≥1000 pg/mL")
        } else {
          None
        }
      },
    },
    {
      id: "phosphorus",
      source: "《2023 检验科危急值速查表》：无机磷 ≤0.3 或 ≥2.58 mmol/L",
      label: "无机磷",
      desc: "≤0.3 或 ≥2.58 mmol/L",
      matches: fn(key) {
        !key.contains("尿") &&
        !key.contains("磷脂") &&
        (
          key.contains("无机磷") ||
          key.contains("血清磷") ||
          key.contains("血磷") ||
          key == "磷" ||
          key == "p" ||
          key == "ip" ||
          key == "phosphate"
        )
      },
      check: fn(val, _) {
        if val <= 0.3 {
          Some("≤0.3 mmol/L")
        } else if val >= 2.58 {
          Some("≥2.58 mmol/L")
        } else {
          None
        }
      },
    },
    {
      id: "total_protein",
      source: "《2023 检验科危急值速查表》：总蛋白 TP ≤30 或 ≥100 g/L",
      label: "总蛋白",
      desc: "≤30 或 ≥100 g/L",
      matches: fn(key) {
        !key.contains("尿") &&
        !key.contains("脑脊液") &&
        !key.contains("比值") &&
        (key.contains("总蛋白") || key == "tp" || key == "total protein")
      },
      check: fn(val, _) {
        if val <= 30.0 {
          Some("≤30 g/L")
        } else if val >= 100.0 {
          Some("≥100 g/L")
        } else {
          None
        }
      },
    },
    {
      id: "albumin",
      source: "《2023 检验科危急值速查表》：白蛋白 ALB ≤20 或 ≥80 g/L",
      label: "白蛋白",
      desc: "≤20 或 ≥80 g/L",
      matches: fn(key) {
        // 排除「前白蛋白」(prealbumin)、微量白蛋白（尿微量白蛋白）、脑脊液白蛋白、
        // 「白蛋白/球蛋白比值」(A/G) 与「白蛋白/肌酐比值」(UACR) 这类比值指标
        if key.contains("尿") ||
          key.contains("前白蛋白") ||
          key.contains("前清蛋白") ||
          key.contains("糖化") ||
          key.contains("微量") ||
          key.contains("脑脊液") ||
          key.contains("电泳") ||
          key.contains("比值") {
          return false
        }
        key.contains("白蛋白") ||
        key.contains("清蛋白") ||
        key == "alb" ||
        key == "albumin" ||
        key == "albin"
      },
      check: fn(val, _) {
        if val <= 20.0 {
          Some("≤20 g/L")
        } else if val >= 80.0 {
          Some("≥80 g/L")
        } else {
          None
        }
      },
    },
    {
      id: "urea",
      source: "《2023 检验科危急值速查表》：尿素 BU ≤1.1 或 ≥28.6 mmol/L",
      label: "尿素",
      desc: "≤1.1 或 ≥28.6 mmol/L",
      matches: fn(key) {
        // 排除尿检（尿尿素/24h尿尿素/尿液尿素）：尿液尿素排泄量不是血尿素危急值。
        // 注意「尿素」本身以「尿」开头，不能一律 contains("尿")——只排除「尿液标本」写法。
        // 尿液标本写法：尿尿素 / 尿液 / 24h(尿) / 其它含「尿」但不含「尿素」的
        // 把「尿素」两个词本身去掉，再看剩下的部分有没有「尿」：
        // 这样 尿尿素 / 尿液尿素 / 24h尿尿素 / 晨尿尿素 都能抓到，而「尿素」「血尿素」不受影响。
        let rest = key.replace(old="尿素", new="")
        let is_urine = key.contains("尿液") ||
          key.contains("24h") ||
          key.contains("24小时") ||
          rest.contains("尿")
        if is_urine || key.contains("比值") {
          return false
        }
        key.contains("尿素") || key == "urea" || key == "bun"
      },
      check: fn(val, _) {
        if val <= 1.1 {
          Some("≤1.1 mmol/L")
        } else if val >= 28.6 {
          Some("≥28.6 mmol/L")
        } else {
          None
        }
      },
    },
    {
      id: "uric_acid",
      source: "《2023 检验科危急值速查表》：尿酸 UA ≥900 μmol/L",
      label: "尿酸",
      desc: "≥900 μmol/L",
      matches: fn(key) {
        // 排除尿检写法——「尿酸」本身以「尿」开头，不能用 has_prefix("尿")；
        // 尿液标本：尿尿酸 / 尿液尿酸 / 24h尿酸 / 尿酸(24h尿) / 尿酸碱度（= 尿 pH）
        // 去掉「尿酸」两字后，剩下部分若仍含「尿」即为尿标本（尿尿酸 / 尿液尿酸 /
        // 尿酸(晨尿) / 24h尿酸）；「尿酸碱度」（尿 pH）单独列出。
        let rest = key.replace(old="尿酸", new="")
        let is_urine = key.contains("24h") ||
          key.contains("24小时") ||
          key.contains("尿酸碱") ||
          rest.contains("尿")
        if is_urine || key.contains("比值") {
          return false
        }
        key.contains("尿酸") ||
        key == "ua" ||
        key == "uric" ||
        key == "uric acid"
      },
      check: fn(val, _) {
        if val >= 900.0 {
          Some("≥900 μmol/L")
        } else {
          None
        }
      },
    },
    {
      id: "cholinesterase",
      source: "《2023 检验科危急值速查表》：胆碱酯酶 CHE ≤2500 U/L（有机磷中毒）",
      label: "胆碱酯酶",
      desc: "≤2500 U/L",
      matches: fn(key) {
        // 排除 乙酰胆碱酯酶（AChE，红细胞/神经肌肉接头的另一种酶）。
        // 注意「假性胆碱酯酶 / 丁酰胆碱酯酶（PChE/BChE）」就是血清胆碱酯酶（CHE）本身，
        // 有机磷中毒危急值 ≤2500 U/L 适用的正是它 —— 不能排除。
        if key.contains("乙酰") {
          return false
        }
        key.contains("胆碱酯酶") || key == "che" || key == "cholinesterase"
      },
      check: fn(val, _) {
        if val <= 2500.0 {
          Some("≤2500 U/L")
        } else {
          None
        }
      },
    },
    {
      id: "myoglobin",
      source: "《2023 检验科危急值速查表》：肌红蛋白 Myo ≥500 或 ≥110 ng/mL（两版并存，本库取 500 更保守）",
      label: "肌红蛋白",
      desc: "≥500 ng/mL",
      matches: fn(key) {
        if key.contains("尿") {
          return false
        }
        key.contains("肌红蛋白") || key == "myo" || key == "myoglobin"
      },
      check: fn(val, _) {
        if val >= 500.0 {
          Some("≥500 ng/mL")
        } else {
          None
        }
      },
    },
    {
      id: "ckmb",
      source: "《2023 检验科危急值速查表》：肌酸激酶同工酶 CK-MB ≥100 U/L",
      label: "肌酸激酶同工酶",
      desc: "≥100 U/L",
      matches: fn(key) {
        key.contains("肌酸激酶同工酶") ||
        key == "ck-mb" ||
        key == "ckmb" ||
        key == "ck_mb"
      },
      check: fn(val, _) { if val >= 100.0 { Some("≥100 U/L") } else { None } },
    },
    {
      id: "hematocrit",
      source: "《2023 检验科危急值速查表》：红细胞压积 HCT ≤20% 或 ≥60%",
      label: "红细胞压积",
      desc: "≤20% 或 ≥60%",
      matches: fn(key) {
        // 排除「网织红细胞比容/压积」「有核红细胞比容」等（不是全血红细胞压积 HCT）
        if key.contains("网织") ||
          key.contains("有核") ||
          key.contains("尿") {
          return false
        }
        key.contains("红细胞压积") ||
        key.contains("红细胞比容") ||
        key.contains("血细胞比容") ||
        key.contains("hct") ||
        key == "pcv"
      },
      check: fn(val, _) {
        if val <= 20.0 {
          Some("≤20%")
        } else if val >= 60.0 {
          Some("≥60%")
        } else {
          None
        }
      },
    },
    {
      id: "rbc",
      source: "《2023 检验科危急值速查表》：红细胞 RBC ≤2.0 或 ≥6.6 ×10¹²/L",
      label: "红细胞",
      desc: "≤2.0 或 ≥6.6 ×10¹²/L",
      matches: fn(key) {
        if key.contains("压积") ||
          key.contains("比容") ||
          key.contains("网织") ||
          key.contains("有核") ||
          key.contains("沉降") ||
          key.contains("分布") ||
          key.contains("平均") ||
          key.contains("脆性") ||
          key.contains("镁") ||
          key.contains("钾") ||
          key.contains("生成素") ||
          key.contains("叶酸") ||
          key.contains("粪便") ||
          key.contains("大便") ||
          key.contains("痰") ||
          key.contains("尿") {
          return false
        }
        key.contains("红细胞") || key == "rbc"
      },
      check: fn(val, _) {
        if val <= 2.0 {
          Some("≤2.0×10¹²/L")
        } else if val >= 6.6 {
          Some("≥6.6×10¹²/L")
        } else {
          None
        }
      },
    },
    {
      id: "pt",
      source: "《2023 检验科危急值速查表》：凝血酶原时间 PT ≥30 s（大多）或 ≤8 s",
      label: "凝血酶原时间",
      desc: "≤8 或 ≥30 s",
      matches: fn(key) {
        if key.contains("inr") ||
          key.contains("国际标准化") ||
          key.contains("活动度") ||
          key.contains("尿") {
          return false
        }
        key.contains("凝血酶原时间") || key == "pt"
      },
      check: fn(val, _) {
        if val <= 8.0 {
          Some("≤8 s")
        } else if val >= 30.0 {
          Some("≥30 s")
        } else {
          None
        }
      },
    },
    {
      id: "triglyceride",
      source: "《体检科危急值》表：脂血 甘油三酯 TG ≥11.3 mmol/L；《中国血脂管理指南》(2023) 重度升高 ≥5.6 mmol/L 显著增加急性胰腺炎风险（本库取 11.3 为脂血级）",
      label: "甘油三酯",
      desc: "≥11.3 mmol/L",
      matches: fn(key) {
        if key.contains("尿") ||
          key.contains("脂蛋白") ||
          key.contains("磷脂") {
          return false
        }
        key.contains("甘油三酯") ||
        key.contains("甘油三脂") ||
        key.contains("三酰甘油") ||
        key == "tg" ||
        key == "trig" ||
        key == "triglyceride"
      },
      check: fn(val, _) {
        if val >= 11.3 {
          Some("≥11.3 mmol/L（脂血）")
        } else {
          None
        }
      },
    },
    {
      id: "anc",
      source: "常用危急值参考：中性粒细胞绝对值 ANC <0.5 ×10⁹/L（粒细胞缺乏，感染风险）",
      label: "中性粒细胞绝对值",
      desc: "<0.5 ×10⁹/L",
      matches: fn(key) {
        if key.contains("尿") ||
          key.contains("百分") ||
          key.contains("比率") ||
          key.contains("比例") {
          return false
        }
        key == "anc" ||
        key == "neut#" ||
        key == "neu#" ||
        key == "中性粒细胞#" ||
        key == "粒细胞#" ||
        (
          key.contains("中性粒细胞") &&
          (key.contains("绝对值") || key.contains("计数"))
        )
      },
      check: fn(val, _) {
        if val < 0.5 {
          Some("低于 0.5×10⁹/L（粒细胞缺乏）")
        } else {
          None
        }
      },
    },
  ]
}

///|
/// 评估一条检验结果的危急值风险。
/// 返回 `{ hit, verify }`：
/// - `hit = Some(...)` 命中危急值；
/// - `verify = Some(msg)` 名称命中规则但单位不匹配或缺参考上限，需要人工核实；
/// - 两者皆空表示未命中。
pub fn assess_critical(item : LabItem) -> CriticalAssessment {
  let key = name_key(item.name)
  if key.is_empty() || is_ratio_name(key) {
    return { hit: None, verify: None, }
  }
  let val = match parse_number(item.value) {
    Some(v) => v
    None => return { hit: None, verify: None, }
  }
  let rules = critical_rules()
  for rule in rules {
    if !(rule.matches)(key) {
      continue
    }
    // 尿素口径：项目名为 BUN / 尿素氮 时，mg/dL 表示「尿素氮 mg/dL」（÷2.8 得 mmol/L 尿素），
    // 而不是尿素 mg/dL（÷6）。旧版把 `BUN 4.0 mg/dL` 当尿素 ÷6 → 0.67 mmol/L → 误报危急值。
    // 把单位改写成 BUN mg/dL，交给 convert_to_standard 的 BUN 分支（不认识的单位保持原样）。
    let unit_for_conv = if rule.id == "urea" &&
      (
        key == "bun" ||
        key.contains("尿素氮") ||
        key.contains("bloodureanitrogen")
      ) &&
      unit_key(item.unit) == "mg/dl" {
      "BUN mg/dL"
    } else {
      item.unit
    }
    match convert_to_standard(rule.id, val, unit_for_conv) {
      None =>
        return {
          hit: None,
          verify: Some(
            "单位「" +
            item.unit +
            "」与" +
            rule.label +
            "不匹配，请核实后判定危急值",
          ),
        }
      Some(norm) => {
        // 肌钙蛋白依赖参考上限，缺失时无法判断「超上限 5 倍」。
        if rule.id == "troponin" {
          match upper_limit_of_raw(item.range) {
            Some(upper) =>
              if upper <= 0.0 {
                return {
                  hit: None,
                  verify: Some(
                    "肌钙蛋白 缺少可解析的参考上限，请补充参考范围后核实危急值",
                  ),
                }
              }
            None =>
              return {
                hit: None,
                verify: Some(
                  "肌钙蛋白 缺少可解析的参考上限，请补充参考范围后核实危急值",
                ),
              }
          }
        }
        match (rule.check)(norm.value, item) {
          None => return { hit: None, verify: None, }
          Some(reason) => {
            let full_reason = if norm.converted {
              "换算为 " +
              format_number(norm.value) +
              " " +
              norm.unit +
              "，" +
              reason
            } else {
              reason
            }
            return {
              hit: Some({
                rule_id: rule.id,
                label: rule.label,
                reason: full_reason,
                source: rule.source,
                item,
              }),
              verify: None,
            }
          }
        }
      }
    }
  }
  { hit: None, verify: None, }
}

///|
/// 规则表的人类可读清单（用于 `labguard rules` 与 README），每行一条。
pub fn list_critical_rules() -> Array[String] {
  critical_rules().map(fn(rule) {
    rule.id + "\t" + rule.label + "\t" + rule.desc
  })
}

///|
/// 规则出处清单：`id\tlabel\t阈值\t出处`，每行一条。
pub fn list_critical_rule_sources() -> Array[String] {
  critical_rules().map(fn(rule) {
    rule.id + "\t" + rule.label + "\t" + rule.desc + "\t" + rule.source
  })
}

///|
/// 按检验项目名称反查规则 id（用规则表的 matches 判定）；未命中任何规则 → None。
pub fn rule_id_for(item : LabItem) -> String? {
  let key = name_key(item.name)
  if key.is_empty() || is_ratio_name(key) {
    return None
  }
  for rule in critical_rules() {
    if (rule.matches)(key) {
      return Some(rule.id)
    }
  }
  None
}
