// labguard CLI：读取检验结果文本 → 判定 → 输出文本或 JSON 报告。

///|
fn usage() -> Unit {
  println("labguard — 医学检验参考值与危急值判定")
  println("")
  println("用法：")
  println(
    "  labguard check <file> [--json|--md]  读取检验结果文件并输出判定报告",
  )
  println("  labguard rules                    列出内置危急值规则")
  println("  labguard --help                   显示帮助")
  println("")
  println(
    "输入格式（每行一条，| 或 Tab 分隔）：名称 | 数值 | 单位 | 参考范围",
  )
  println("示例：  血钾 | 6.8 | mmol/L | 3.5-5.5")
}

///|
fn run_check(path : String, format : String) -> Unit {
  let text = @fs.read_file_to_string(path) catch {
    _ => {
      println("读取文件失败：" + path)
      return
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
    } else {
      "text"
    }
    run_check(path, format)
    return
  }
  println("未知命令：" + cmd)
  usage()
}
