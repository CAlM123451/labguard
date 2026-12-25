// labguard CLI：读取检验结果文本 → 判定 → 输出文本或 JSON 报告。

///|
fn usage() -> Unit {
  println("labguard — 医学检验参考值与危急值判定")
  println("")
  println("用法：")
  println("  labguard check <file> [--json|--md] [--age N] [--sex M|F] [--ref]")
  println(
    "      --age/--sex 给定时自动派生 eGFR/校正钙/AG/渗透压；--ref 用国标区间补全空参考范围",
  )
  println(
    "  labguard rules                      列出内置危急值规则（含出处）",
  )
  println(
    "  labguard calc <creatinine_umol> <age> <M|F>   eGFR（CKD-EPI 2021）",
  )
  println("  labguard calc corrected_calcium <总钙mmol/L> <白蛋白g/L>")
  println("  labguard calc anion_gap <Na> <Cl> <HCO3>    阴离子间隙")
  println(
    "  labguard calc osmolarity <Na> <血糖mmol/L> <尿素mmol/L>  血浆渗透压",
  )
  println(
    "  labguard interval <项目> <年龄> <M|F>        按中国标准（WS/T 404 / 780）查参考区间",
  )
  println("  labguard rules-src                  列出规则 + 出处")
  println("  labguard --version                  显示版本")
  println("  labguard --help                     显示帮助")
  println("")
  println(
    "输入格式（每行一条，| 或 Tab 分隔）：名称 | 数值 | 单位 | 参考范围",
  )
  println("示例：  血钾 | 6.8 | mmol/L | 3.5-5.5")
  println("")
  println(
    "退出码：0 = 未发现危急值；2 = 发现危急值；1 = 参数或读取错误",
  )
}

///|
fn run_check(
  path : String,
  format : String,
  age : Double?,
  sex : @labguard.Sex?,
  auto_ref : Bool,
) -> Int32 {
  let text = @fs.read_file_to_string(path) catch {
    _ => {
      println("读取文件失败：" + path)
      return 1
    }
  }
  let raw_items = @labguard.parse_items(text)
  let items = if auto_ref {
    match (age, sex) {
      (Some(a), Some(sx)) =>
        @labguard.fill_ranges_from_standard(raw_items, a, sx)
      _ => raw_items
    }
  } else {
    raw_items
  }
  let report = @labguard.analyze(items)
  if format == "json" {
    let base = @labguard.report_to_json(report)
    let derived = @labguard.derive_notes(items, age, sex)
    if derived.length() > 0 {
      // 在 JSON 根部追加 "derived" 数组（简单文本级拼接：去掉末尾 } 再补字段）
      let trimmed = base.trim()
      let body = trimmed[0:trimmed.length() - 1].to_owned()
      let sb = StringBuilder()
      sb.write_string(body)
      sb.write_string(",\n\"derived\": [")
      for i, d in derived {
        if i > 0 {
          sb.write_string(",")
        }
        sb.write_string(
          "{\"id\":\"" +
          d.id +
          "\",\"label\":\"" +
          d.label +
          "\",\"value\":\"" +
          d.value +
          "\",\"unit\":\"" +
          d.unit +
          "\",\"note\":\"" +
          d.note +
          "\"}",
        )
      }
      sb.write_string("]\n}")
      println(sb.to_string())
    } else {
      println(base)
    }
  } else if format == "md" {
    let md = @labguard.report_to_markdown(report)
    let derived = @labguard.derive_notes(items, age, sex)
    if derived.length() > 0 {
      let sb = StringBuilder()
      sb.write_string(md)
      sb.write_string(
        "\n## 派生指标\n\n| 指标 | 数值 | 单位 | 说明 |\n| --- | --- | --- | --- |\n",
      )
      for d in derived {
        sb.write_string(
          "| " +
          d.label +
          " | " +
          d.value +
          " | " +
          d.unit +
          " | " +
          d.note +
          " |\n",
        )
      }
      println(sb.to_string())
    } else {
      println(md)
    }
  } else {
    let txt = @labguard.report_to_text(report)
    let derived = @labguard.derive_notes(items, age, sex)
    if derived.length() > 0 {
      let sb = StringBuilder()
      sb.write_string(txt)
      sb.write_string("\n派生指标：\n")
      for d in derived {
        sb.write_string(
          "  * " +
          d.label +
          " = " +
          d.value +
          " " +
          d.unit +
          "（" +
          d.note +
          "）\n",
        )
      }
      println(sb.to_string())
    } else {
      println(txt)
    }
  }
  // 有危急值 → 退出码 2，便于脚本/CI 据此告警；无危急值 → 0。
  if report.criticals.length() > 0 {
    2
  } else {
    0
  }
}

///|
fn main {
  let args = @env.args()
  // args[0] 为程序名
  if args.length() < 2 {
    usage()
    return
  }
  let cmd = args[1]
  if cmd == "--help" || cmd == "-h" || cmd == "help" {
    usage()
    return
  }
  if cmd == "--version" || cmd == "-V" {
    println("labguard 0.1.0")
    return
  }
  if cmd == "rules" {
    for line in @labguard.list_critical_rules() {
      println(line)
    }
    return
  }
  if cmd == "rules-src" {
    for line in @labguard.list_critical_rule_sources() {
      println(line)
    }
    return
  }
  if cmd == "calc" {
    run_calc(args)
    return
  }
  if cmd == "interval" {
    run_interval(args)
    return
  }
  if cmd == "check" {
    if args.length() < 3 {
      println(
        "缺少输入文件路径。用法：labguard check <file> [--json|--md]",
      )
      return
    }
    let path = args[2]
    let format = if args.length() >= 4 && args[3] == "--json" {
      "json"
    } else if args.length() >= 4 && args[3] == "--md" {
      "md"
    } else {
      "text"
    }
    // 解析 --age <岁> 与 --sex <M|F>（任意顺序，可缺省）
    let mut age : Double? = None
    let mut sex : @labguard.Sex? = None
    let mut auto_ref = false
    for i in 3..<args.length() {
      if args[i] == "--age" && i + 1 < args.length() {
        age = @labguard.parse_number(args[i + 1])
      } else if args[i] == "--sex" && i + 1 < args.length() {
        sex = parse_sex(args[i + 1])
      } else if args[i] == "--ref" {
        auto_ref = true
      }
    }
    let code = run_check(path, format, age, sex, auto_ref)
    if code != 0 {
      @env.exit(code)
    }
    return
  }
  println("未知命令：" + cmd)
  usage()
  @env.exit(1)
}

///|
fn parse_sex(s : String) -> @labguard.Sex? {
  let t = s.trim().to_upper()
  if t == "M" || t == "MALE" || t == "男" {
    Some(@labguard.Male)
  } else if t == "F" || t == "FEMALE" || t == "女" {
    Some(@labguard.Female)
  } else {
    None
  }
}

///|
fn run_calc(args : Array[String]) -> Unit {
  if args.length() < 3 {
    println("用法：labguard calc <操作> ...（见 --help）")
    return
  }
  let op = args[2]
  if op == "egfr" {
    if args.length() < 6 {
      println("用法：labguard calc egfr <肌酐 μmol/L> <年龄> <M|F>")
      return
    }
    match
      (
        @labguard.parse_number(args[3]),
        @labguard.parse_number(args[4]),
        parse_sex(args[5]),
      ) {
      (Some(c), Some(a), Some(s)) =>
        match @labguard.ckd_epi_2021(c, a, s) {
          Some(r) => {
            println(
              "eGFR = " + @labguard.format_number(r.egfr) + " mL/min/1.73m²",
            )
            println("分期：" + r.stage)
            println("公式：" + r.note)
          }
          None =>
            println(
              "输入超出适用范围（肌酐须 >0，年龄 18~120）",
            )
        }
      _ =>
        println(
          "参数无效（肌酐/年龄须为数字，性别须 M 或 F）",
        )
    }
    return
  }
  if op == "corrected_calcium" {
    if args.length() < 5 {
      println(
        "用法：labguard calc corrected_calcium <总钙 mmol/L> <白蛋白 g/L>",
      )
      return
    }
    match (@labguard.parse_number(args[3]), @labguard.parse_number(args[4])) {
      (Some(c), Some(a)) =>
        match @labguard.corrected_calcium(c, a) {
          Some(v) =>
            println(
              "校正钙 = " +
              @labguard.format_number(v) +
              " mmol/L（Payne 公式：总钙 + 0.02 × (40 − 白蛋白 g/L)）",
            )
          None => println("输入超出范围")
        }
      _ => println("参数无效")
    }
    return
  }
  if op == "anion_gap" {
    if args.length() < 6 {
      println("用法：labguard calc anion_gap <Na> <Cl> <HCO3>")
      return
    }
    match
      (
        @labguard.parse_number(args[3]),
        @labguard.parse_number(args[4]),
        @labguard.parse_number(args[5]),
      ) {
      (Some(na), Some(cl), Some(h)) =>
        match @labguard.anion_gap(na, cl, h) {
          Some(v) =>
            println(
              "阴离子间隙 AG = " +
              @labguard.format_number(v) +
              " mmol/L（参考 8~14）",
            )
          None => println("输入超出范围")
        }
      _ => println("参数无效")
    }
    return
  }
  if op == "osmolarity" {
    if args.length() < 6 {
      println(
        "用法：labguard calc osmolarity <Na> <血糖 mmol/L> <尿素 mmol/L>",
      )
      return
    }
    match
      (
        @labguard.parse_number(args[3]),
        @labguard.parse_number(args[4]),
        @labguard.parse_number(args[5]),
      ) {
      (Some(na), Some(g), Some(u)) =>
        match @labguard.plasma_osmolarity(na, g, u) {
          Some(v) =>
            println(
              "血浆计算渗透压 = " +
              @labguard.format_number(v) +
              " mOsm/kg（参考 275~295）",
            )
          None => println("输入超出范围")
        }
      _ => println("参数无效")
    }
    return
  }
  if op == "hco3" {
    if args.length() < 5 {
      println("用法：labguard calc hco3 <pH> <PaCO2 mmHg>")
      return
    }
    match (@labguard.parse_number(args[3]), @labguard.parse_number(args[4])) {
      (Some(ph), Some(paco2)) =>
        match @labguard.hco3_from_ph_paco2(ph, paco2) {
          Some(v) =>
            println(
              "HCO3⁻（推算） = " +
              @labguard.format_number(v) +
              " mmol/L（Henderson-Hasselbalch：0.0301 × PaCO2 × 10^(pH−6.1)）",
            )
          None => println("输入超出范围（pH 6.5~8.0，PaCO2 0~200）")
        }
      _ => println("参数无效")
    }
    return
  }
  if op == "sbe" {
    if args.length() < 5 {
      println("用法：labguard calc sbe <pH> <HCO3 mmol/L>")
      return
    }
    match (@labguard.parse_number(args[3]), @labguard.parse_number(args[4])) {
      (Some(ph), Some(h)) =>
        match @labguard.standard_base_excess(ph, h) {
          Some(v) =>
            println(
              "标准碱剩余 SBE = " +
              @labguard.format_number(v) +
              " mmol/L（0.9287 × (HCO3⁻ − 24.4 + 14.83 × (pH − 7.40))）",
            )
          None => println("输入超出范围")
        }
      _ => println("参数无效")
    }
    return
  }
  if op == "aa_gradient" {
    if args.length() < 6 {
      println(
        "用法：labguard calc aa_gradient <PaO2 mmHg> <PaCO2 mmHg> <FiO2 0~1>",
      )
      return
    }
    match
      (
        @labguard.parse_number(args[3]),
        @labguard.parse_number(args[4]),
        @labguard.parse_number(args[5]),
      ) {
      (Some(pao2), Some(paco2), Some(fio2)) =>
        match @labguard.aa_gradient(pao2, paco2, fio2) {
          Some(v) =>
            println(
              "A-a 梯度 = " +
              @labguard.format_number(v) +
              " mmHg（吸空气正常约 <15~20，随年龄升高）",
            )
          None => println("输入超出范围（FiO2 须在 0~1）")
        }
      _ => println("参数无效")
    }
    return
  }
  if op == "pf_ratio" {
    if args.length() < 5 {
      println("用法：labguard calc pf_ratio <PaO2 mmHg> <FiO2 0~1>")
      return
    }
    match (@labguard.parse_number(args[3]), @labguard.parse_number(args[4])) {
      (Some(pao2), Some(fio2)) =>
        match @labguard.pf_ratio(pao2, fio2) {
          Some(v) =>
            println(
              "氧合指数 PaO2/FiO2 = " +
              @labguard.format_number(v) +
              " mmHg（≤300 提示氧合受损）",
            )
          None => println("输入超出范围")
        }
      _ => println("参数无效")
    }
    return
  }
  println(
    "未知操作：" +
    op +
    "（支持 egfr / corrected_calcium / anion_gap / osmolarity / aa_gradient / pf_ratio）",
  )
}

///|
fn run_interval(args : Array[String]) -> Unit {
  if args.length() < 5 {
    println("用法：labguard interval <项目> <年龄（岁）> <M|F>")
    return
  }
  let analyte = args[2]
  match (@labguard.parse_number(args[3]), parse_sex(args[4])) {
    (Some(age), Some(sex)) =>
      match @labguard.lookup_interval(analyte, age, sex) {
        Some(r) => {
          println(
            r.label +
            "：" +
            @labguard.format_number(r.low) +
            " ~ " +
            @labguard.format_number(r.high) +
            " " +
            r.unit,
          )
          println(
            "适用：" +
            r.sex +
            "，" +
            @labguard.format_number(r.age_min) +
            "~" +
            @labguard.format_number(r.age_max) +
            " 岁",
          )
          println("来源：" + r.source)
        }
        None =>
          println(
            "该人群无覆盖（项目未收录，或年龄/性别不在标准范围）",
          )
      }
    _ => println("参数无效（年龄须为数字，性别须 M 或 F）")
  }
}
