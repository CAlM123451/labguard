// labguard CLI：读取检验结果文本 → 判定 → 输出文本或 JSON 报告。

///|
fn usage() -> Unit {
  println("labguard — 医学检验参考值与危急值判定")
  println("")
  println("用法：")
  println(
    "  labguard check <file> [--json|--md]  读取检验结果文件并输出判定报告",
  )
  println("  labguard rules                      列出内置危急值规则")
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
fn run_check(path : String, format : String) -> Int32 {
  let text = @fs.read_file_to_string(path) catch {
    _ => {
      println("读取文件失败：" + path)
      return 1
    }
  }
  let items = @labguard.parse_items(text)
  let report = @labguard.analyze(items)
  if format == "json" {
    println(@labguard.report_to_json(report))
  } else if format == "md" {
    println(@labguard.report_to_markdown(report))
  } else {
    println(@labguard.report_to_text(report))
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
    } else if args.length() >= 4 && args[3] == "--strict" {
      "text"
    } else {
      "text"
    }
    let code = run_check(path, format)
    if code != 0 {
      @env.exit(code)
    }
    return
  }
  println("未知命令：" + cmd)
  usage()
  @env.exit(1)
}
