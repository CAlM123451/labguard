// labguard CLI：读取检验结果文本 → 判定 → 输出文本或 JSON 报告。

///|
fn usage() -> Unit {
  println("labguard — 医学检验参考值与危急值判定")
  println("")
  println("用法：")
  println(
    "  labguard check <file> [--json|--md|--slip] [--age N] [--sex M|F] [--ref] [--audit]",
  )
  println(
    "      --age/--sex 派生 eGFR/校正钙/AG/渗透压；--ref 用国标补全空参考范围；--slip 化验单样式；--audit 复核（仪器判定 vs 国标）",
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
    "  labguard calc ca_p_product <总钙mmol/L> <无机磷mmol/L>  钙磷乘积",
  )
  println(
    "  labguard calc hba1c-ifcc <HbA1c %>            NGSP(%) → IFCC(mmol/mol)",
  )
  println(
    "  labguard calc urine-protein <尿蛋白mg/dL> <24h尿量mL>   24h 尿蛋白定量",
  )
  println(
    "  labguard calc egfr_cys <胱抑素C mg/L> <年龄> <M|F>      eGFR（CKD-EPI 2021 胱抑素C）",
  )
  println(
    "  labguard calc egfr_crcys <肌酐> <胱抑素C> <年龄> <M|F>   eGFR（肌酐-胱抑素C 联合）",
  )
  println(
    "  labguard calc ldl <TC> <HDL-C> <TG> mmol/L           LDL-C（Friedewald 估算）",
  )
  println(
    "  labguard calc na-corrected <血钠> <血糖> mmol/L       高血糖校正血钠（Katz）",
  )
  println(
    "  labguard calc cga-risk <eGFR> <UACR mg/g>          KDIGO CGA 风险分级",
  )
  println(
    "  labguard interval <项目> <年龄> <M|F>        按中国标准（WS/T 404 / 780）查参考区间",
  )
  println("  labguard rules-src                  列出规则 + 出处")
  println(
    "  labguard validate <项目> <年龄> <M|F> <值1> <值2> ...   按 WS/T 402 验证参考区间（≥20 个值）",
  )
  println(
    "  labguard mc <pi|int|boot|perm> <参数...>   概率/统计模拟（mc 包：pi 估计 / 积分 / bootstrap / 置换检验）",
  )
  println(
    "  labguard clean <csv 文件>             数据清洗报告（clean 包：CSV 解析 + 缺失/离群）",
  )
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
async fn run_check(
  path : String,
  format : String,
  age : Double?,
  sex : @labguard.Sex?,
  auto_ref : Bool,
  audit : Bool,
) -> Int32 {
  let text = @fs.read_text(path) catch {
    _ => {
      cli_error("读取文件失败：" + path)
      return 1
    }
  }
  let raw_items = @labguard.parse_items(text)
  // --audit 模式：输入是 5 列（名称|值|单位|仪器判定），不能按 4 列（第 4 列=参考范围）解析。
  // 这里在 audit 模式下改用「国标区间」作为 range，这样判定/危急值仍能算（按国标）。
  let raw_items = if audit {
    match (age, sex) {
      (Some(a), Some(sx)) => {
        let out : Array[@labguard.LabItem] = []
        for it in @labguard.parse_audit_items(text) {
          let (name, value, unit, _ins) = it
          let evaluated = match
            (
              @labguard.parse_number(value),
              @labguard.lookup_interval(name, a, sx),
            ) {
            (Some(v), Some(row)) =>
              match @labguard.normalize_interval_value(name, row, v, unit) {
                Some(norm) => Some((norm, row))
                None => None
              }
            _ => None
          }
          match evaluated {
            Some((norm, row)) =>
              out.push({
                name,
                value: @labguard.format_number(norm.value),
                unit: norm.unit,
                range: @labguard.format_number(row.low) +
                "-" +
                @labguard.format_number(row.high),
              })
            None => out.push({ name, value, unit, range: "", })
          }
        }
        out
      }
      _ => raw_items
    }
  } else {
    raw_items
  }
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
    let derived = @labguard.derive_notes(items, age, sex)
    if derived.length() > 0 {
      println(@labguard.report_to_json_with_derived(report, derived))
    } else {
      println(@labguard.report_to_json(report))
    }
  } else if format == "md" {
    let md = @labguard.report_to_markdown(report)
    let derived = @labguard.derive_notes(items, age, sex)
    if derived.length() > 0 {
      println(md + "\n" + @labguard.derived_to_markdown(derived))
    } else {
      println(md)
    }
  } else if format == "slip" {
    println(@labguard.report_to_slip(report))
  } else {
    let txt = @labguard.report_to_text(report)
    let derived = @labguard.derive_notes(items, age, sex)
    if derived.length() > 0 {
      println(txt + "\n" + @labguard.derived_to_text(derived))
    } else {
      println(txt)
    }
  }
  // --audit：复核（仪器判定 vs 国标判定）。需要 --age/--sex（国标按年龄性别）。
  if audit {
    match (age, sex) {
      (Some(a), Some(sx)) => {
        let r = @labguard.audit_items(text, a, sx)
        println("\n--- 复核（仪器判定 vs 国标判定）---")
        println(@labguard.audit_to_text(r))
      }
      _ =>
        println(
          "\n--audit 需要同时给 --age 与 --sex（国标区间按年龄性别）",
        )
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
async fn main {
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
    println("labguard 0.14.2")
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
  if cmd == "validate" {
    run_validate(args)
    return
  }
  if cmd == "mc" {
    run_mc(args)
    return
  }
  if cmd == "clean" {
    run_clean(args)
    return
  }
  if cmd == "sigma" {
    run_sigma(args)
    return
  }
  if cmd == "ba" {
    run_ba(args)
    return
  }
  if cmd == "ii" {
    run_ii(args)
    return
  }
  if cmd == "youden" || cmd == "dca" {
    run_threshold_eval(cmd, args)
    return
  }
  if cmd == "mtest" {
    run_mtest(args)
    return
  }
  if cmd == "mv" {
    run_mv(args)
    return
  }
  if cmd == "cdl" {
    run_cdl(args)
    return
  }
  if cmd == "hd" {
    run_hd(args)
    return
  }
  if cmd == "rcv-u" {
    run_rcv_u(args)
    return
  }
  if cmd == "trans" {
    run_trans(args)
    return
  }
  if cmd == "refci" {
    run_refci(args)
    return
  }
  if cmd == "lms" {
    run_lms(args)
    return
  }
  if cmd == "cooccur" {
    run_cooccur(args)
    return
  }
  if cmd == "robust" {
    run_robust(args)
    return
  }
  if cmd == "impute" {
    run_impute(args)
    return
  }
  if cmd == "validate-csv" {
    run_validate_csv(args)
    return
  }
  if cmd == "mas" {
    run_mas(args)
    return
  }
  if cmd == "distfit" {
    run_distfit(args)
    return
  }
  if cmd == "pri" {
    run_pri(args)
    return
  }
  if cmd == "trend" {
    run_trend(args)
    return
  }
  if cmd == "import" {
    run_import(args)
    return
  }
  if cmd == "audit" {
    run_audit(args)
    return
  }
  if cmd == "diff" {
    run_diff(args)
    return
  }
  if cmd == "proximity" {
    run_proximity(args)
    return
  }
  if cmd == "loinc" {
    if args.length() >= 3 {
      println(args[2] + "\t" + @labguard.loinc_of(args[2]))
    } else {
      for line in @labguard.list_loinc() {
        println(line)
      }
    }
    return
  }
  if cmd == "delta" {
    run_delta(args)
    return
  }
  if cmd == "check" {
    if args.length() < 3 {
      cli_error(
        "缺少输入文件路径。用法：labguard check <file> [--json|--md|--slip]",
      )
      @env.exit(1)
      return
    }
    let path = args[2]
    // 所有选项均可任意排列；格式、年龄和性别在一次遍历中解析并严格校验。
    let mut format = "text"
    let mut age : Double? = None
    let mut sex : @labguard.Sex? = None
    let mut auto_ref = false
    let mut audit = false
    let mut parse_error = ""
    let mut i = 3
    while i < args.length() {
      let arg = args[i]
      if arg == "--age" {
        if i + 1 >= args.length() {
          parse_error = "--age 缺少参数"
        } else {
          match @labguard.parse_number(args[i + 1]) {
            Some(v) =>
              if v >= 0.0 {
                age = Some(v)
              } else {
                parse_error = "--age 必须是非负数字"
              }
            None => parse_error = "--age 参数无效：" + args[i + 1]
          }
        }
        i = i + 2
      } else if arg == "--sex" {
        if i + 1 >= args.length() {
          parse_error = "--sex 缺少参数"
        } else {
          match parse_sex(args[i + 1]) {
            Some(s) => sex = Some(s)
            None =>
              parse_error = "--sex 参数无效（须 M 或 F）：" +
                args[i + 1]
          }
        }
        i = i + 2
      } else if arg == "--ref" {
        auto_ref = true
        i = i + 1
      } else if arg == "--audit" {
        audit = true
        i = i + 1
      } else if arg == "--json" || arg == "--md" || arg == "--slip" {
        if format != "text" {
          parse_error = "--json / --md / --slip 只能选择一个"
        } else if arg == "--json" {
          format = "json"
        } else if arg == "--md" {
          format = "md"
        } else {
          format = "slip"
        }
        i = i + 1
      } else {
        parse_error = "未知选项：" + arg
        i = i + 1
      }
      if !parse_error.is_empty() {
        break
      }
    }
    if !parse_error.is_empty() {
      println(parse_error)
      @env.exit(1)
      return
    }
    if (auto_ref || audit) && (age is None || sex is None) {
      println("--ref / --audit 需要同时给 --age 与 --sex")
      @env.exit(1)
      return
    }
    let code = run_check(path, format, age, sex, auto_ref, audit)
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
/// 命令行参数/读取错误：打印原因并以 1 退出，避免自动化调用方误判成功。
fn cli_error(message : String) -> Unit {
  println(message)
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
    cli_error("用法：labguard calc <操作> ...（见 --help）")
    return
  }
  let op = args[2]
  if op == "egfr_cys" {
    if args.length() < 6 {
      cli_error(
        "用法：labguard calc egfr_cys <胱抑素C mg/L> <年龄> <M|F>",
      )
      return
    }
    match
      (
        @labguard.parse_number(args[3]),
        @labguard.parse_number(args[4]),
        parse_sex(args[5]),
      ) {
      (Some(c), Some(a), Some(s)) =>
        match @labguard.ckd_epi_2021_cys(c, a, s) {
          Some(r) => {
            println(
              "eGFR（胱抑素C） = " +
              @labguard.format_number(r.egfr) +
              " mL/min/1.73m²",
            )
            println("分期：" + r.stage)
            println("公式：" + r.note)
          }
          None =>
            println(
              "输入超出适用范围（胱抑素C 须 >0，年龄 18~120）",
            )
        }
      _ =>
        cli_error(
          "参数无效（胱抑素C/年龄须为数字，性别须 M 或 F）",
        )
    }
    return
  }
  if op == "egfr_crcys" {
    if args.length() < 7 {
      cli_error(
        "用法：labguard calc egfr_crcys <肌酐 μmol/L> <胱抑素C mg/L> <年龄> <M|F>",
      )
      return
    }
    match
      (
        @labguard.parse_number(args[3]),
        @labguard.parse_number(args[4]),
        @labguard.parse_number(args[5]),
        parse_sex(args[6]),
      ) {
      (Some(cr), Some(cy), Some(a), Some(s)) =>
        match @labguard.ckd_epi_2021_cr_cys(cr, cy, a, s) {
          Some(r) => {
            println(
              "eGFR（肌酐-胱抑素C） = " +
              @labguard.format_number(r.egfr) +
              " mL/min/1.73m²",
            )
            println("分期：" + r.stage)
            println("公式：" + r.note)
          }
          None =>
            println(
              "输入超出适用范围（肌酐/胱抑素C 须 >0，年龄 18~120）",
            )
        }
      _ =>
        cli_error(
          "参数无效（肌酐/胱抑素C/年龄须为数字，性别须 M 或 F）",
        )
    }
    return
  }
  if op == "egfr" {
    if args.length() < 6 {
      cli_error("用法：labguard calc egfr <肌酐 μmol/L> <年龄> <M|F>")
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
        cli_error(
          "参数无效（肌酐/年龄须为数字，性别须 M 或 F）",
        )
    }
    return
  }
  if op == "corrected_calcium" {
    if args.length() < 5 {
      cli_error(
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
      _ => cli_error("参数无效")
    }
    return
  }
  if op == "anion_gap" {
    if args.length() < 6 {
      cli_error("用法：labguard calc anion_gap <Na> <Cl> <HCO3>")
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
      _ => cli_error("参数无效")
    }
    return
  }
  if op == "osmolarity" {
    if args.length() < 6 {
      cli_error(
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
      _ => cli_error("参数无效")
    }
    return
  }
  if op == "hco3" {
    if args.length() < 5 {
      cli_error("用法：labguard calc hco3 <pH> <PaCO2 mmHg>")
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
      _ => cli_error("参数无效")
    }
    return
  }
  if op == "sbe" {
    if args.length() < 5 {
      cli_error("用法：labguard calc sbe <pH> <HCO3 mmol/L>")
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
      _ => cli_error("参数无效")
    }
    return
  }
  if op == "ca_p_product" {
    if args.length() < 5 {
      cli_error(
        "用法：labguard calc ca_p_product <总钙 mmol/L> <无机磷 mmol/L>",
      )
      return
    }
    match (@labguard.parse_number(args[3]), @labguard.parse_number(args[4])) {
      (Some(ca), Some(p)) =>
        match @labguard.calcium_phosphate_product(ca, p) {
          Some(v) =>
            println(
              "钙磷乘积 Ca×P = " +
              @labguard.format_number(v) +
              " mmol²/L²（>4.5 提示转移性钙化风险）",
            )
          None => println("输入超出范围（总钙/无机磷须 >0）")
        }
      _ => cli_error("参数无效")
    }
    return
  }
  if op == "hba1c-ifcc" {
    if args.length() < 4 {
      cli_error("用法：labguard calc hba1c-ifcc <HbA1c %>")
      return
    }
    match @labguard.parse_number(args[3]) {
      Some(ngsp) =>
        match @labguard.hba1c_ngsp_to_ifcc(ngsp) {
          Some(v) =>
            println(
              "IFCC = " +
              @labguard.format_number(v) +
              " mmol/mol（NGSP " +
              @labguard.format_number(ngsp) +
              "% → (NGSP − 2.15) × 10.929）",
            )
          None =>
            println("输入超出范围（HbA1c 须 >0 且换算后非负）")
        }
      None => cli_error("参数无效")
    }
    return
  }
  if op == "urine-protein" {
    if args.length() < 5 {
      cli_error(
        "用法：labguard calc urine-protein <尿蛋白 mg/dL> <24h 尿量 mL>",
      )
      return
    }
    match (@labguard.parse_number(args[3]), @labguard.parse_number(args[4])) {
      (Some(c), Some(vol)) =>
        match @labguard.urine_protein_24h(c, vol) {
          Some(v) =>
            println(
              "24h 尿蛋白 = " +
              @labguard.format_number(v) +
              " mg/24h（" +
              @labguard.urine_protein_grade(v) +
              "）",
            )
          None =>
            println("输入超出范围（浓度须 ≥0、尿量须 >0）")
        }
      _ => cli_error("参数无效")
    }
    return
  }
  if op == "ldl" {
    if args.length() < 6 {
      cli_error(
        "用法：labguard calc ldl <总胆固醇 mmol/L> <HDL-C mmol/L> <甘油三酯 mmol/L>",
      )
      return
    }
    match
      (
        @labguard.parse_number(args[3]),
        @labguard.parse_number(args[4]),
        @labguard.parse_number(args[5]),
      ) {
      (Some(tc), Some(hdl), Some(tg)) =>
        match @labguard.ldl_friedewald(tc, hdl, tg) {
          Some(v) =>
            println(
              "LDL-C（Friedewald 估算） = " +
              @labguard.format_number(v) +
              " mmol/L（TC − HDL-C − TG/2.2；参考 <3.4）",
            )
          None =>
            println(
              "输入不适用（TG 须 <4.5 mmol/L；TC>0、HDL/TG ≥0 且 TC > HDL-C 时结果非负）",
            )
        }
      _ => cli_error("参数无效")
    }
    return
  }
  if op == "na-corrected" {
    if args.length() < 5 {
      cli_error(
        "用法：labguard calc na-corrected <血钠 mmol/L> <血糖 mmol/L>",
      )
      return
    }
    match (@labguard.parse_number(args[3]), @labguard.parse_number(args[4])) {
      (Some(na), Some(glu)) =>
        match @labguard.corrected_sodium(na, glu) {
          Some(v) =>
            println(
              "校正血钠 = " +
              @labguard.format_number(v) +
              " mmol/L（Katz：Na + 1.6 × (血糖 − 5.55) / 5.55）",
            )
          None =>
            println(
              "输入不适用（血钠须 >0，血糖须 >5.55 mmol/L）",
            )
        }
      _ => cli_error("参数无效")
    }
    return
  }
  if op == "cga-risk" {
    if args.length() < 5 {
      cli_error("用法：labguard calc cga-risk <eGFR> <UACR mg/g>")
      return
    }
    match (@labguard.parse_number(args[3]), @labguard.parse_number(args[4])) {
      (Some(egfr), Some(uacr)) =>
        match @labguard.kdigo_cga_risk(egfr, uacr) {
          Some(r) =>
            println(
              "KDIGO CGA 风险 = " +
              r +
              "（eGFR " +
              @labguard.format_number(egfr) +
              "；UACR " +
              @labguard.format_number(uacr) +
              " mg/g）",
            )
          None => println("输入不适用（eGFR 须 >0，UACR 须 ≥0）")
        }
      _ => cli_error("参数无效")
    }
    return
  }
  if op == "aa_gradient" {
    if args.length() < 6 {
      cli_error(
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
      _ => cli_error("参数无效")
    }
    return
  }
  if op == "pf_ratio" {
    if args.length() < 5 {
      cli_error("用法：labguard calc pf_ratio <PaO2 mmHg> <FiO2 0~1>")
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
      _ => cli_error("参数无效")
    }
    return
  }
  println(
    "未知操作：" +
    op +
    "（支持 egfr / egfr_cys / egfr_crcys / corrected_calcium / anion_gap / osmolarity / ldl / na-corrected / cga-risk / aa_gradient / pf_ratio / ca_p_product / hba1c-ifcc / urine-protein）",
  )
}

///|
fn run_interval(args : Array[String]) -> Unit {
  if args.length() < 5 {
    cli_error("用法：labguard interval <项目> <年龄（岁）> <M|F>")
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
    _ => cli_error("参数无效（年龄须为数字，性别须 M 或 F）")
  }
}

///|
async fn run_validate(args : Array[String]) -> Unit {
  // 两种用法：
  //   validate <项目> <年龄> <M|F> <值1> <值2> ...       （命令行给值）
  //   validate <项目> <年龄> <M|F> --file <文件.csv>      （从 CSV 读值；每行一个数，或 "值" 列）
  if args.length() < 5 {
    cli_error(
      "用法：labguard validate <项目> <年龄> <M|F> <值1> <值2> ...  或  ... --file samples.csv",
    )
    return
  }
  let analyte = args[2]
  match (@labguard.parse_number(args[3]), parse_sex(args[4])) {
    (Some(age), Some(sex)) => {
      let samples : Array[Double] = []
      let mut file_mode = false
      for i in 5..<args.length() {
        if args[i] == "--file" && i + 1 < args.length() {
          file_mode = true
          let path = args[i + 1]
          let text = @fs.read_text(path) catch {
            _ => {
              println("读取文件失败：" + path)
              return
            }
          }
          // CSV：每行一个数（可有表头/注释）；空行与 # 跳过；非数字忽略
          let cols = text.split("\n")
          for raw in cols {
            let line = raw.trim().to_owned()
            if line.is_empty() || line.has_prefix("#") {
              continue
            }
            // 取该行第一列（逗号分隔）
            let cells = line
              .split(",")
              .map(fn(c) { c.trim().to_owned() })
              .collect()
            let first = if cells.length() > 0 { cells[0] } else { "" }
            match @labguard.parse_number(first) {
              Some(v) => samples.push(v)
              None => ()
            }
          }
        } else {
          match @labguard.parse_number(args[i]) {
            Some(v) => samples.push(v)
            None => if !file_mode { println("忽略非数字：" + args[i]) }
          }
        }
      }
      match @labguard.validate_interval_by_name(analyte, age, sex, samples) {
        Some(r) => {
          println(
            "样本 " +
            r.n.to_string() +
            " 个，超出 " +
            r.out_of_range.to_string() +
            " 个，超出比例 " +
            @labguard.format_number(r.ratio * 100.0) +
            "%",
          )
          println((if r.pass { "通过：" } else { "未通过：" }) + r.note)
        }
        None =>
          println(
            "该人群无参考区间可验证（项目未收录或年龄/性别未覆盖）",
          )
      }
    }
    _ => cli_error("参数无效（年龄须为数字，性别须 M 或 F）")
  }
}

///|
fn run_delta(args : Array[String]) -> Unit {
  if args.length() < 5 {
    cli_error(
      "用法：labguard delta <项目> <上次值> <本次值> [--cva N] [--z N]",
    )
    println(
      "       CVi 自动取文献近似值；CVa 默认 2.0%（可用 --cva 指定本院值）；Z 默认 1.96（可用 --z 指定）",
    )
    return
  }
  let analyte = args[2]
  match (@labguard.parse_number(args[3]), @labguard.parse_number(args[4])) {
    (Some(prev), Some(cur)) => {
      let mut cva = 2.0
      let mut z = 1.96
      let mut prob = false
      for i in 5..<args.length() {
        if args[i] == "--prob" {
          prob = true
        } else if args[i] == "--cva" && i + 1 < args.length() {
          match @labguard.parse_number(args[i + 1]) {
            Some(v) => cva = v
            None => ()
          }
        } else if args[i] == "--z" && i + 1 < args.length() {
          match @labguard.parse_number(args[i + 1]) {
            Some(v) => z = v
            None => ()
          }
        }
      }
      match @labguard.cvi_of(analyte) {
        Some(cvi) =>
          match @labguard.delta_check(prev, cur, cva, cvi, z) {
            Some(r) => {
              println(
                analyte +
                "：" +
                @labguard.format_number(prev) +
                " → " +
                @labguard.format_number(cur) +
                "（变化 " +
                @labguard.format_number(r.change_percent) +
                "%）",
              )
              println(r.note)
              println(
                (if r.significant { "显著：" } else { "不显著：" }) +
                "|变化| " +
                (if r.significant { ">" } else { "≤" }) +
                " RCV " +
                @labguard.format_number(r.rcv_percent) +
                "% → " +
                (if r.significant {
                  "值得关注（变化超出生物+分析波动）"
                } else {
                  "在生理波动 + 分析误差范围内"
                }),
              )
              if prob {
                match
                  @labguard.bayesian_rcv_probability(r.change_percent, cva, cvi) {
                  Some(p) =>
                    println(
                      "贝叶斯视角：这次变化为「超出随机波动」的尾部概率 ≈ " +
                      @labguard.format_number(p * 100.0) +
                      "%",
                    )
                  None => ()
                }
              }
            }
            None => println("输入超出范围（两值须 >0）")
          }
        None =>
          println(
            "未收录该项目的 CVi（可用 --cva 与手动 CVi；或项目名写常见别名如 血钾/肌酐/血糖）",
          )
      }
    }
    _ => cli_error("参数无效（上次值/本次值须为数字）")
  }
}

///|
fn run_proximity(args : Array[String]) -> Unit {
  if args.length() < 4 {
    cli_error(
      "用法：labguard proximity <值> <阈值> [--cvi N] [--cva N] [--k N]",
    )
    println("       cvi 默认 4.8（血钾）；cva 默认 1.0；k 默认 1")
    return
  }
  match (@labguard.parse_number(args[2]), @labguard.parse_number(args[3])) {
    (Some(v), Some(t)) => {
      let mut cvi = 4.8
      let mut cva = 1.0
      let mut k = 1
      for i in 4..<args.length() {
        if args[i] == "--cvi" && i + 1 < args.length() {
          match @labguard.parse_number(args[i + 1]) {
            Some(x) => cvi = x
            None => ()
          }
        } else if args[i] == "--cva" && i + 1 < args.length() {
          match @labguard.parse_number(args[i + 1]) {
            Some(x) => cva = x
            None => ()
          }
        } else if args[i] == "--k" && i + 1 < args.length() {
          match @labguard.parse_number(args[i + 1]) {
            Some(x) => k = x.to_int()
            None => ()
          }
        }
      }
      match @labguard.proximity_assess(v, t, cva, cvi, k) {
        Some(r) => {
          println("CPS：" + r.grade)
          println(r.note)
        }
        None =>
          println(
            "输入无效（值须 >0；CVa/CVi 不能同时为 0；k 须 ≥1）",
          )
      }
    }
    _ => cli_error("参数无效")
  }
}

///|
async fn run_audit(args : Array[String]) -> Unit {
  if args.length() < 5 {
    cli_error("用法：labguard audit <文件> <年龄> <M|F>")
    println(
      "      文件每行：名称 | 数值 | 单位 | 仪器判定（↑/↓/高/低/正常/空）",
    )
    return
  }
  let path = args[2]
  let text = @fs.read_text(path) catch {
    _ => {
      cli_error("读取文件失败：" + path)
      return
    }
  }
  match (@labguard.parse_number(args[3]), parse_sex(args[4])) {
    (Some(age), Some(sex)) => {
      let r = @labguard.audit_items(text, age, sex)
      println(@labguard.audit_to_text(r))
    }
    _ => cli_error("参数无效（年龄须为数字，性别须 M 或 F）")
  }
}

///|
fn run_diff(args : Array[String]) -> Unit {
  if args.length() < 7 {
    cli_error(
      "用法：labguard diff <项目> <年龄> <M|F> <本院低> <本院高> <值1> <值2> ...",
    )
    return
  }
  match
    (
      @labguard.parse_number(args[3]),
      parse_sex(args[4]),
      @labguard.parse_number(args[5]),
      @labguard.parse_number(args[6]),
    ) {
    (Some(age), Some(sex), Some(lo), Some(hi)) => {
      let samples : Array[Double] = []
      for i in 7..<args.length() {
        match @labguard.parse_number(args[i]) {
          Some(v) => samples.push(v)
          None => ()
        }
      }
      match @labguard.diff_interval(args[2], age, sex, samples, lo, hi) {
        Some(d) => println(@labguard.interval_diff_to_text(d))
        None => println("该项目/人群未收录，或样本为空")
      }
    }
    _ => cli_error("参数无效")
  }
}

///|
/// LIS 导入：读 HL7 v2 ORU 或 CSV → LabItem → 判定/危急值（可带 --age/--sex 派生）。
async fn run_import(args : Array[String]) -> Unit {
  if args.length() < 3 {
    cli_error(
      "用法：labguard import <hl7|csvexport 文件> [--age N --sex M|F]",
    )
    return
  }
  let path = args[2]
  let text = @fs.read_text(path) catch {
    _ => {
      cli_error("读取文件失败：" + path)
      return
    }
  }
  let (items, kind) = @labguard.import_lis_text(text)
  println("导入 " + kind + "：" + items.length().to_string() + " 条")
  let report = @labguard.analyze(items)
  println(@labguard.report_to_text(report))
  // 可选：--age/--sex 派生
  let mut age : Double? = None
  let mut sex : @labguard.Sex? = None
  for i in 3..<args.length() {
    if args[i] == "--age" && i + 1 < args.length() {
      age = @labguard.parse_number(args[i + 1])
    } else if args[i] == "--sex" && i + 1 < args.length() {
      sex = parse_sex(args[i + 1])
    }
  }
  let derived = @labguard.derive_notes(items, age, sex)
  if derived.length() > 0 {
    println("\n派生指标：\n" + @labguard.derived_to_text(derived))
  }
}

///|
fn run_pri(args : Array[String]) -> Unit {
  if args.length() < 5 {
    cli_error(
      "用法：labguard pri <当前值> <历史值1> <历史值2> ... [--cvi N --cva N]",
    )
    return
  }
  match @labguard.parse_number(args[2]) {
    None => {
      println("当前值须为数字")
      return
    }
    Some(cur) => {
      let hist : Array[Double] = []
      let mut cvi = 4.8
      let mut cva = 1.0
      let mut i = 3
      while i < args.length() {
        if args[i] == "--cvi" && i + 1 < args.length() {
          match @labguard.parse_number(args[i + 1]) {
            Some(x) => cvi = x
            None => ()
          }
          i = i + 2
        } else if args[i] == "--cva" && i + 1 < args.length() {
          match @labguard.parse_number(args[i + 1]) {
            Some(x) => cva = x
            None => ()
          }
          i = i + 2
        } else {
          match @labguard.parse_number(args[i]) {
            Some(x) => hist.push(x)
            None => ()
          }
          i = i + 1
        }
      }
      match @labguard.personalized_interval(hist, cva, cvi, 1.96) {
        Some(p) => {
          println(p.note)
          match @labguard.pri_verdict(cur, hist, cva, cvi, 1.96) {
            Some(v) =>
              println(
                "当前值 " +
                @labguard.format_number(cur) +
                " → 个体化区间内：" +
                (if v == "in" {
                  "内"
                } else if v == "high" {
                  "高（超出 PRI 上界）"
                } else {
                  "低（低于 PRI 下界）"
                }),
              )
            None => ()
          }
        }
        None => println("需要至少 2 个历史值（且 >0）")
      }
    }
  }
}

///|
fn run_trend(args : Array[String]) -> Unit {
  if args.length() < 4 {
    cli_error(
      "用法：labguard trend <值1> <值2> <值3> ... [--cvi N --cva N]",
    )
    return
  }
  let series : Array[Double] = []
  let mut cvi = 4.8
  let mut cva = 1.0
  let mut i = 2
  while i < args.length() {
    if args[i] == "--cvi" && i + 1 < args.length() {
      match @labguard.parse_number(args[i + 1]) {
        Some(x) => cvi = x
        None => ()
      }
      i = i + 2
    } else if args[i] == "--cva" && i + 1 < args.length() {
      match @labguard.parse_number(args[i + 1]) {
        Some(x) => cva = x
        None => ()
      }
      i = i + 2
    } else {
      match @labguard.parse_number(args[i]) {
        Some(x) => series.push(x)
        None => ()
      }
      i = i + 1
    }
  }
  match @labguard.trend_score(series, cva, cvi, 1.96) {
    Some(score) =>
      println(
        "趋势评分 TrendScore = " +
        @labguard.format_number(score) +
        " / 100（0=无趋势，100=强单向变化；≥95 才建议关注——稳态 P95 校准，见 docs/TREND_CALIBRATION.md）",
      )
    None => println("需要至少 3 个数值（且 >0、CVa/CVi 合法）")
  }
}

///|
async fn run_mas(args : Array[String]) -> Unit {
  if args.length() < 3 {
    cli_error(
      "用法：labguard mas <检验结果文件>（4 列：名称|值|单位|参考范围）",
    )
    return
  }
  let path = args[2]
  let text = @fs.read_text(path) catch {
    _ => {
      cli_error("读取文件失败：" + path)
      return
    }
  }
  let r = @labguard.multi_abnormality_score(
    @labguard.analyze(@labguard.parse_items(text)),
  )
  println(r.note)
  if r.top.length() > 0 {
    for t in r.top {
      println("  · " + t)
    }
  }
}

///|
fn run_distfit(args : Array[String]) -> Unit {
  if args.length() < 4 {
    cli_error("用法：labguard distfit <值1> <值2> ...（≥8 个）")
    return
  }
  let xs : Array[Double] = []
  for i in 2..<args.length() {
    match @labguard.parse_number(args[i]) {
      Some(v) => xs.push(v)
      None => ()
    }
  }
  match @labguard.distribution_fit(xs) {
    Some(r) => println(r.note)
    None => println("需要 ≥8 个数值（且不全相等）")
  }
}

///|
/// mc 子命令：概率/统计模拟（pi 估计、积分、bootstrap、置换检验）。
fn run_mc(args : Array[String]) -> Unit {
  if args.length() < 3 {
    cli_error("用法：labguard mc <pi|int|boot|perm> <参数...>")
    println("  mc pi <n>                    估计 π（n 次采样）")
    println(
      "  mc int <n>                   蒙特卡洛积分 ∫0^1 x² dx（理论 1/3）",
    )
    println("  mc boot <B> <值1> <值2> ...  bootstrap 均值 95% CI")
    println("  mc perm <B> <a...> -- <b...> 两样本置换检验")
    return
  }
  let sub = args[2]
  if sub == "pi" {
    let n = if args.length() >= 4 { int_of(args[3]) } else { 100000 }
    let r = @mc.Pcg32::new(20261226UL, 1UL)
    match @mc.mc_pi(r, n) {
      Some(v) =>
        println(
          "估计 π = " +
          @labguard.format_number(v) +
          "（n=" +
          n.to_string() +
          "）",
        )
      None => println("n 须 >0")
    }
    return
  }
  if sub == "int" {
    let n = if args.length() >= 4 { int_of(args[3]) } else { 100000 }
    let r = @mc.Pcg32::new(20261226UL, 1UL)
    match @mc.mc_integrate(r, fn(x) { x * x }, n) {
      Some(v) =>
        println(
          "∫0^1 x² dx ≈ " +
          @labguard.format_number(v) +
          "（理论 " +
          @labguard.format_number(1.0 / 3.0) +
          "）",
        )
      None => println("n 须 >0")
    }
    return
  }
  if sub == "boot" {
    if args.length() < 5 {
      println("用法：mc boot <B> <值1> <值2> ...")
      return
    }
    let b = int_of(args[3])
    let data : Array[Double] = []
    for i in 4..<args.length() {
      match @labguard.parse_number(args[i]) {
        Some(v) => data.push(v)
        None => ()
      }
    }
    let r = @mc.Pcg32::new(20261226UL, 1UL)
    match @mc.bootstrap_means(r, data, b) {
      Some(means) => {
        let sorted = means.copy()
        sorted.sort()
        match (@mc.quantile(sorted, 0.025), @mc.quantile(sorted, 0.975)) {
          (Some(lo), Some(hi)) =>
            println(
              "bootstrap 均值 95% CI = [" +
              @labguard.format_number(lo) +
              ", " +
              @labguard.format_number(hi) +
              "]（B=" +
              b.to_string() +
              "）",
            )
          _ => println("分位数失败")
        }
      }
      None => cli_error("参数无效")
    }
    return
  }
  if sub == "perm" {
    println(
      "用法：mc perm <B> <a...> -- <b...>（示例见 docs/MC_CLEAN.md）",
    )
    return
  }
  println("未知子命令：" + sub)
}

///|
/// clean 子命令：对 CSV 做清洗报告（解析 + 缺失/离群统计）。
async fn run_clean(args : Array[String]) -> Unit {
  if args.length() < 3 {
    cli_error("用法：labguard clean <csv 文件>")
    return
  }
  let path = args[2]
  let text = @fs.read_text(path) catch {
    _ => {
      cli_error("读取文件失败：" + path)
      return
    }
  }
  let table = @clean.parse_csv(text)
  println(@clean.clean_report(table))
}

///|
/// 字符串 → Int（解析失败 → 0）。
fn int_of(s : String) -> Int32 {
  match @labguard.parse_number(s) {
    Some(v) => v.to_int()
    None => 0
  }
}

///|
/// validate-csv：对 CSV 做「校验」（内置示例规则；实际可按需扩展）。
async fn run_validate_csv(args : Array[String]) -> Unit {
  if args.length() < 3 {
    cli_error("用法：labguard validate-csv <csv 文件>")
    println(
      "      示例规则：首列 Required + 数值列 NonNegative（演示）",
    )
    return
  }
  let path = args[2]
  let text = @fs.read_text(path) catch {
    _ => {
      cli_error("读取文件失败：" + path)
      return
    }
  }
  let table = @clean.parse_csv(text)
  let rules : Array[@clean.Rule] = []
  if table.header.length() > 0 {
    rules.push(@clean.Required(table.header[0]))
  }
  println(@clean.validate_report(table, rules))
}

///|
/// cooccur：异常共现贝叶斯 —— 给定「已知异常」→ 建议关注（按 lift 降序）。
fn run_cooccur(args : Array[String]) -> Unit {
  if args.length() < 3 {
    cli_error(
      "用法：labguard cooccur <异常1> <异常2> ...（如 ALT 血清钠）",
    )
    return
  }
  let abnormal : Array[String] = []
  for i in 2..<args.length() {
    abnormal.push(args[i])
  }
  let rows = @labguard.cooccur_suggest(abnormal, 5, 2.0)
  println(@labguard.cooccur_text(abnormal, rows))
}

///|
/// lms：LMS 法（Cole 1992）—— 读 CSV 一列数值 → 拟合 L/M/S → 输出 2.5%–97.5% + 对照（均值±SD）。
async fn run_lms(args : Array[String]) -> Unit {
  // 用法：labguard lms --file <csv>   （CSV 第一列为数值；跳过表头）
  let mut path = ""
  for i in 2..<args.length() {
    if args[i] == "--file" && i + 1 < args.length() {
      path = args[i + 1]
    }
  }
  if path.is_empty() {
    cli_error(
      "用法：labguard lms --file <csv 文件>（第一列为数值，跳过表头）",
    )
    return
  }
  let text = @fs.read_text(path) catch {
    _ => {
      cli_error("读取文件失败：" + path)
      return
    }
  }
  let xs : Array[Double] = []
  for line in text.split("\n") {
    let t = line.trim()
    if t.is_empty() || t.has_prefix("#") {
      continue
    }
    let parts = t.split(",").map(fn(x) { x.trim().to_owned() }).collect()
    let first = parts[0]
    match @labguard.parse_number(first) {
      Some(v) => xs.push(v)
      None => () // 表头或非数字 → 跳过
    }
  }
  match @labguard.lms_fit(xs) {
    Some(r) => {
      println(r.note)
      match @labguard.normal_interval(xs) {
        Some((lo, hi)) =>
          println(
            "对照 均值±1.96SD：[" +
            @labguard.format_number(lo) +
            ", " +
            @labguard.format_number(hi) +
            "]" +
            (if lo < 0.0 {
              "  ← 下界为负（偏态指标不适合正态区间）"
            } else {
              ""
            }),
          )
        None => ()
      }
    }
    None => println("样本不足（需 ≥20 个正数）")
  }
}

///|
/// refci：参考限的置信区间（二项秩法）—— 读 CSV 一列数值 → 输出 2.5%/97.5% 的 95% CI。
async fn run_refci(args : Array[String]) -> Unit {
  let mut path = ""
  for i in 2..<args.length() {
    if args[i] == "--file" && i + 1 < args.length() {
      path = args[i + 1]
    }
  }
  if path.is_empty() {
    cli_error(
      "用法：labguard refci --file <csv 文件>（第一列为数值）",
    )
    return
  }
  let text = @fs.read_text(path) catch {
    _ => {
      cli_error("读取文件失败：" + path)
      return
    }
  }
  let xs : Array[Double] = []
  for line in text.split("\n") {
    let t = line.trim()
    if t.is_empty() || t.has_prefix("#") {
      continue
    }
    let parts = t.split(",").map(fn(x) { x.trim().to_owned() }).collect()
    match @labguard.parse_number(parts[0]) {
      Some(v) => xs.push(v)
      None => ()
    }
  }
  xs.sort()
  println("n=" + xs.length().to_string() + "（排序后）")
  for p in [0.025, 0.975] {
    match @labguard.ref_limit_ci(xs, p, 0.05) {
      Some(ci) => println("  p=" + @labguard.format_number(p) + " " + ci.note)
      None =>
        println(
          "  p=" +
          @labguard.format_number(p) +
          " → 样本不足，95% 秩区间不存在",
        )
    }
  }
}

///|
/// trans：参考区间转应用验证（CLSI EP28-A3c 的 20 人规则）。
fn run_trans(args : Array[String]) -> Unit {
  if args.length() < 4 {
    cli_error("用法：labguard trans <超出人数 e> <样本数 n>")
    println(
      "      如：labguard trans 2 20 → 接受（CLSI EP28-A3c：e≤2）",
    )
    return
  }
  let e = int_of(args[2])
  let n = int_of(args[3])
  match @labguard.transference_verdict(e, n) {
    Some(v) =>
      println(
        "e=" +
        e.to_string() +
        " / n=" +
        n.to_string() +
        " → " +
        @labguard.trans_text(v),
      )
    None => cli_error("参数无效（需 0 ≤ e ≤ n 且 n > 0）")
  }
}

///|
/// rcv-u：不确定度感知的 RCV —— 经典 RCV + 测量不确定度 u（U_rel/k）。
fn run_rcv_u(args : Array[String]) -> Unit {
  if args.length() < 5 {
    cli_error("用法：labguard rcv-u <CVi%> <CVa%> <U_rel%> [k=2]")
    return
  }
  let cvi = parse_or(args[2], -1.0)
  let cva = parse_or(args[3], -1.0)
  let u_rel = parse_or(args[4], -1.0)
  let k = if args.length() >= 6 { parse_or(args[5], 2.0) } else { 2.0 }
  match @labguard.standard_uncertainty(u_rel, k) {
    None => cli_error("参数无效")
    Some(u) =>
      match
        (
          @labguard.rcv_uncertainty(cvi, cva, u, 1.96),
          @labguard.rcv_uncertainty(cvi, cva, 0.0, 1.96),
        ) {
        (Some(ru), Some(rc)) =>
          println(
            "u = U_rel/k = " +
            @labguard.format_number(u) +
            "%；RCV_u = " +
            @labguard.format_number(ru) +
            "%（经典 RCV = " +
            @labguard.format_number(rc) +
            "%）",
          )
        _ => cli_error("参数无效")
      }
  }
}

///|
/// 字符串 → Double（解析失败 → 默认值 d）。
fn parse_or(s : String, d : Double) -> Double {
  match @labguard.parse_number(s) {
    Some(v) => v
    None => d
  }
}

///|
/// hd：Harrell-Davis 分位数 —— 读 CSV 一列数值 → 输出 p=2.5%/50%/97.5% 的 HD 估计（对照次序统计量）。
async fn run_hd(args : Array[String]) -> Unit {
  let mut path = ""
  for i in 2..<args.length() {
    if args[i] == "--file" && i + 1 < args.length() {
      path = args[i + 1]
    }
  }
  if path.is_empty() {
    cli_error(
      "用法：labguard hd --file <csv 文件>（第一列为数值）",
    )
    return
  }
  let text = @fs.read_text(path) catch {
    _ => {
      cli_error("读取文件失败：" + path)
      return
    }
  }
  let xs : Array[Double] = []
  for line in text.split("\n") {
    let t = line.trim()
    if t.is_empty() || t.has_prefix("#") {
      continue
    }
    let parts = t.split(",").map(fn(x) { x.trim().to_owned() }).collect()
    match @labguard.parse_number(parts[0]) {
      Some(v) => xs.push(v)
      None => ()
    }
  }
  xs.sort()
  let n = xs.length()
  println("n=" + n.to_string())
  for p in [0.025, 0.5, 0.975] {
    let hd = @labguard.hd_quantile(xs, p)
    let oq = @labguard.order_quantile(xs, p)
    match (hd, oq) {
      (Some(h), Some(o)) =>
        println(
          "  p=" +
          @labguard.format_number(p) +
          "  HD=" +
          @labguard.format_number(h) +
          "  次序统计量=" +
          @labguard.format_number(o),
        )
      _ => println("  p=" + @labguard.format_number(p) + " → 样本不足")
    }
  }
}

///|
/// cdl：临床决策阈值（CDL）判定 —— 与 «参考区间» 不同层的「是否达标/有病」。
fn run_cdl(args : Array[String]) -> Unit {
  if args.length() >= 3 && args[2] == "--list" {
    for r in @labguard.list_cdl_rules() {
      println(r)
    }
    return
  }
  if args.length() < 5 {
    cli_error(
      "用法：labguard cdl <名称> <数值> <单位>（或 labguard cdl --list）",
    )
    println("      例：labguard cdl 血糖 7.2 mmol/L")
    return
  }
  let name = args[2]
  let value = parse_or(args[3], -1.0)
  let unit = args[4]
  match @labguard.assess_cdl(name, value, unit) {
    Some(h) => {
      println("CDL 命中：" + h.label)
      println("  " + h.message)
      println("  出处：" + h.source)
    }
    None => println("未达到内置 CDL（或该项目不在 CDL 表内）")
  }
}

///|
/// mv：多变量参考区域（2 变量）—— Mahalanobis D² vs χ²(2) 95%。
fn run_mv(args : Array[String]) -> Unit {
  if args.length() < 9 {
    cli_error("用法：labguard mv <x1> <x2> <m1> <m2> <v1> <v2> <cov>")
    println(
      "      例：labguard mv 6 150 4 140 1 1 0.5 → D²=112 → 超出",
    )
    return
  }
  let x1 = parse_or(args[2], 0.0)
  let x2 = parse_or(args[3], 0.0)
  let m1 = parse_or(args[4], 0.0)
  let m2 = parse_or(args[5], 0.0)
  let v1 = parse_or(args[6], 1.0)
  let v2 = parse_or(args[7], 1.0)
  let cov = parse_or(args[8], 0.0)
  match @labguard.mv_ref_2(x1, x2, m1, m2, v1, v2, cov) {
    Some(r) => println(r.note)
    None =>
      cli_error("协方差矩阵奇异（v1·v2 ≤ cov²）或参数无效")
  }
}

///|
/// mtest：多重检验 —— k 项化验「至少 1 项异常」的概率 + Bonferroni 阈值。
fn run_mtest(args : Array[String]) -> Unit {
  if args.length() < 3 {
    cli_error("用法：labguard mtest <k项> [α=0.05]")
    return
  }
  let k = int_of(args[2])
  let alpha = if args.length() >= 4 { parse_or(args[3], 0.05) } else { 0.05 }
  match @labguard.prob_any_abnormal(k, alpha) {
    Some(p) => {
      println(
        "k=" +
        k.to_string() +
        " 项（每项假阳性 " +
        @labguard.format_number(alpha * 100.0) +
        "%）→ 至少 1 项异常概率 = " +
        @labguard.format_number(p * 100.0) +
        "%",
      )
      match @labguard.bonferroni_threshold(alpha, k) {
        Some(t) =>
          println(
            "Bonferroni 校正阈值 = " +
            @labguard.format_number(t) +
            "（α/k）",
          )
        None => ()
      }
    }
    None => cli_error("参数无效")
  }
}

///|
/// youden / dca：阈值评价 —— Youden 最优截断 + DCA 净获益。
fn run_threshold_eval(cmd : String, args : Array[String]) -> Unit {
  // 解析 --cases / --controls（后面跟逗号分隔的数值）
  let mut cases : Array[Double] = []
  let mut controls : Array[Double] = []
  for i in 2..<args.length() {
    if args[i] == "--cases" && i + 1 < args.length() {
      cases = parse_csv_nums(args[i + 1])
    } else if args[i] == "--controls" && i + 1 < args.length() {
      controls = parse_csv_nums(args[i + 1])
    }
  }
  if cmd == "youden" {
    if args.length() < 3 {
      cli_error(
        "用法：labguard youden <阈值1,阈值2,...> --cases 7.5,8,9 --controls 4,5,6",
      )
      return
    }
    let ths = parse_csv_nums(args[2])
    match @labguard.youden_scan(cases, controls, ths) {
      Some(pts) =>
        match @labguard.best_youden(pts) {
          Some(b) =>
            println(
              "最优截断：" +
              @labguard.format_number(b.threshold) +
              "（灵敏度 " +
              @labguard.format_number(b.sensitivity) +
              "%，特异度 " +
              @labguard.format_number(b.specificity) +
              "%，Youden J=" +
              @labguard.format_number(b.youden) +
              "）",
            )
          None => println("无结果")
        }
      None => cli_error("参数无效（需 cases/controls/阈值 均非空）")
    }
    return
  }
  // dca
  if args.length() < 4 {
    cli_error(
      "用法：labguard dca <阈值> <pt> --cases 7.5,8,9 --controls 4,5,6",
    )
    return
  }
  let t = parse_or(args[2], 7.0)
  let pt = parse_or(args[3], 0.2)
  match @labguard.net_benefit(cases, controls, t, pt) {
    Some(nb) =>
      println(
        "阈值 " +
        @labguard.format_number(t) +
        " 的净获益 NB = " +
        @labguard.format_number(nb) +
        "（pt=" +
        @labguard.format_number(pt) +
        "）",
      )
    None => cli_error("参数无效")
  }
}

///|
/// 逗号分隔数字 → Array[Double]。
fn parse_csv_nums(s : String) -> Array[Double] {
  let out : Array[Double] = []
  for part in s.split(",") {
    match @labguard.parse_number(part.trim().to_owned()) {
      Some(v) => out.push(v)
      None => ()
    }
  }
  out
}

///|
/// 读 CSV 第一列为数字数组（缺失 → NaN）。
async fn read_col_nums(path : String) -> Array[Double]? {
  let text = @fs.read_text(path) catch {
    _ => {
      cli_error("读取文件失败：" + path)
      return None
    }
  }
  let xs : Array[Double] = []
  let mut first = true
  for line in text.split("\n") {
    let t = line.trim()
    if t.is_empty() || t.has_prefix("#") {
      continue
    }
    let parts = t.split(",").map(fn(x) { x.trim().to_owned() }).collect()
    match @labguard.parse_number(parts[0]) {
      Some(v) => {
        xs.push(v)
        first = false
      }
      None =>
        if first {
          // 首行非数字 → 当表头跳过（不混进数据）
          first = false
        } else {
          xs.push(0.0 / 0.0) // 后续非数字 → 缺失（NaN）
        }
    }
  }
  Some(xs)
}

///|
async fn run_robust(args : Array[String]) -> Unit {
  let mut path = ""
  for i in 2..<args.length() {
    if args[i] == "--file" && i + 1 < args.length() {
      path = args[i + 1]
    }
  }
  if path.is_empty() {
    cli_error(
      "用法：labguard robust --file <csv 文件>（第一列为数值）",
    )
    return
  }
  match read_col_nums(path) {
    None => ()
    Some(xs) =>
      match @clean.robust_outliers(xs) {
        Some(r) => println(@clean.robust_text(r))
        None => println("样本不足（需 ≥4 个数值）")
      }
  }
}

///|
async fn run_impute(args : Array[String]) -> Unit {
  let mut path = ""
  for i in 2..<args.length() {
    if args[i] == "--file" && i + 1 < args.length() {
      path = args[i + 1]
    }
  }
  if path.is_empty() {
    cli_error(
      "用法：labguard impute --file <csv 文件>（第一列为数值；非数字/空 → 缺失）",
    )
    return
  }
  match read_col_nums(path) {
    None => ()
    Some(xs) =>
      match @clean.impute_median(xs) {
        Some(out) => {
          let mut filled = 0
          for i, _ in out {
            if xs[i].is_nan() {
              filled = filled + 1
            }
          }
          println(
            "中位插补完成：共 " +
            out.length().to_string() +
            " 个，填补缺失 " +
            filled.to_string() +
            " 个",
          )
        }
        None => println("全缺失，无法插补")
      }
  }
}

///|
/// ii：个体性指数 —— 给定 CVi% 与 CVtot% → II = CVi/CVg + 判读。
fn run_ii(args : Array[String]) -> Unit {
  if args.length() < 4 {
    cli_error(
      "用法：labguard ii <CVi%> <CVtot%>（如 labguard ii 4.8 12.7）",
    )
    return
  }
  let cvi = parse_or(args[2], -1.0)
  let cvtot = parse_or(args[3], -1.0)
  match @labguard.index_of_individuality(cvi, cvtot) {
    Some(r) => println(r.note)
    None => cli_error("参数无效（需 CVi>0、CVtot>CVi）")
  }
}

///|
fn run_sigma(args : Array[String]) -> Unit {
  if args.length() < 5 {
    cli_error(
      "用法：labguard sigma <TEa%> <bias%> <CV%>（如 labguard sigma 7.5 2.0 1.5）",
    )
    return
  }
  let tea = parse_or(args[2], -1.0)
  let bias = parse_or(args[3], 0.0)
  let cv = parse_or(args[4], -1.0)
  match @labguard.sigma_metric(tea, bias, cv) {
    Some(r) => {
      println(r.note)
      println("  推荐质控规则：" + @labguard.sigma_qc_rule(r.sigma))
    }
    None => cli_error("参数无效（TEa>0、CV>0）")
  }
}

///|
fn run_ba(args : Array[String]) -> Unit {
  if args.length() < 4 {
    cli_error("用法：labguard ba <A:1,2,3> <B:1.1,2.1,2.9>")
    return
  }
  let a = parse_csv_nums_ba(args[2])
  let b = parse_csv_nums_ba(args[3])
  match @labguard.bland_altman(a, b) {
    Some(r) => {
      println(r.note)
      match @labguard.icc_approx(a, b) {
        Some(icc) => println("  ICC(近似) = " + @labguard.format_number(icc))
        None => ()
      }
    }
    None => cli_error("参数无效（需两组等长且 n≥2）")
  }
}

///|
fn parse_csv_nums_ba(s : String) -> Array[Double] {
  let out : Array[Double] = []
  for part in s.split(",") {
    match @labguard.parse_number(part.trim().to_owned()) {
      Some(v) => out.push(v)
      None => ()
    }
  }
  out
}
