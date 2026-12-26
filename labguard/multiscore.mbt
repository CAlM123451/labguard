// 多指标联合异常评分（Multi-analyte Abnormality Score, MAS）—— 算力/统计驱动的新算法。
//
// 动机：labguard 目前对每个项目单独判（低/正常/高）——但临床上「**多个指标同时异常**」比单个更危险
// （比如 ALT+AST 同高、K 高 + 肌酐高）。单个规则视角是「各管各的」。
// MAS 把一个报告里的所有异常「合成一个 0~100 的联合异常分」，并把「哪些指标贡献」说清楚。
//
// 方法（可解释、无参数学习）：
//   1. 每个有判定的项 → 求「偏离 z」：
//        z = |x − 参考区间的中心| / 半宽（Between: 中心=(low+high)/2，半宽=(high−low)/2）
//        单边（<、>）→ 用「越界距离 / 界值」的 0.5 近似？ → 这里统一用「越界后的相对偏离」：
//        - 低（x < low）：z = (low − x) / max(|low|, 1e−9)
//        - 高（x > high）：z = (x − high) / max(|high|, 1e−9)
//        - 正常：z = 0
//       （注：这是「相对越界」的粗略尺度，0~无上界；为避免极端值主导，按 softcap 处理）
//   2. 单项贡献 = min(z, 1)（每个指标最多贡献 1）→ 联合分 = 100 × (1 − ∏(1 − w_i))？ 
//      更简单可解释：**联合分 = 100 × (1 − e^(−Σ w_i))**，w_i = min(z, 1) × 权重（危急值项权重 1.5，其余 1.0）
//      → 项越多、越偏离，分越高，趋近 100；单个 z=1 的项 ≈ 63 分，2 项 ≈ 86 分。
//   3. 返回：score + 贡献项（按 z 降序）+ 说明。
//
// 诚实说明：**启发式**（不是临床评分）——用于「一屏之内看整体有多异常」，需人工复核。

///|
/// 单项的「越界 z」：**只在越界时调用**（调用方已保证 judge_value != NormalN），
/// 所以这里不需要判断「是否越界」——直接按方向取边界算。
fn breach_z(value : Double, rf : RangeForm) -> Double {
  match rf {
    Between(low, high) =>
      if value < low {
        (low - value) / (if low > 1.0 { low } else { 1.0 })
      } else {
        (value - high) / (if high > 1.0 { high } else { 1.0 })
      }
    AtLeast(v, _) => (v - value) / (if v > 1.0 { v } else { 1.0 })
    AtMost(v, _) => (value - v) / (if v > 1.0 { v } else { 1.0 })
  }
}

///|
/// 多指标联合异常评分结果。
#derive(Debug, Eq)
pub(all) struct MasResult {
  score : Double // 0~100
  n_abnormal : Int32 // 异常项个数
  top : Array[String] // 贡献最大的项（"名称 z=…"）
  note : String
}

///|
/// 多指标联合异常评分（MAS 0~100）：
///   对每个「可判定且越界」的条目：w = min(z, 1)（危急值命中 ×1.5）；
///   score = 100 × (1 − exp(−Σ w))。
/// 输入报告 → MasResult；无异常 → score 0。
pub fn multi_abnormality_score(report : Report) -> MasResult {
  let mut ws = 0.0
  let mut n_abnormal = 0
  let contribs : Array[(Double, String)] = []
  for j in report.items {
    match (parse_number(j.item.value), parse_range(j.item.range)) {
      (Some(v), Some(rf)) => {
        let lv = judge_value(v, rf)
        if lv != NormalN {
          let z = breach_z(v, rf)
          let mut w = if z > 1.0 { 1.0 } else { z }
          // 命中危急值 → 权重 ×1.5
          let is_crit = report.criticals.any(fn(c) {
            c.item.name == j.item.name && c.item.value == j.item.value
          })
          if is_crit {
            w = w * 1.5
          }
          if w > 0.0 {
            ws = ws + w
            n_abnormal = n_abnormal + 1
            contribs.push((w, j.item.name + " z=" + format_number(z)))
          }
        }
      }
      _ => ()
    }
  }
  let score = 100.0 * (1.0 - @math.exp(-ws))
  // 按 w 降序（插入排序，项数小）
  let sorted = contribs.copy()
  for i in 1..<sorted.length() {
    let cur = sorted[i]
    let mut k = i
    while k > 0 && sorted[k - 1].0 < cur.0 {
      sorted[k] = sorted[k - 1]
      k = k - 1
    }
    sorted[k] = cur
  }
  let top : Array[String] = []
  for i in 0..<sorted.length() {
    if i < 5 {
      top.push(sorted[i].1)
    }
  }
  {
    score,
    n_abnormal,
    top,
    note: "MAS=" +
    format_number(score) +
    " / 100（异常 " +
    n_abnormal.to_string() +
    " 项，Σw=" +
    format_number(ws) +
    "）" +
    (if top.length() > 0 { "；主要贡献：" + top.join("、") } else { "" }),
  }
}
