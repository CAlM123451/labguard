// 个体化参考区间（Personalized Reference Interval, PRI）与趋势评分（TrendScore）—— 新算法。
//
// 背景（文献）：
//   - 群体参考区间（PRi）是「健康人群 95% 区间」；但对「个体」而言，其自身稳态围绕一个「设定点(set point)」
//     波动（个体内变异 CVi），远小于个体间变异 CVg → 个体化区间更窄、更敏感（Harris 1974; Fraser）。
//   - 个体化参考区间（PRI）的常用构造：
//       set point ≈ 历史结果均值（或指数加权移动平均 EWMA）
//       PRI = set point ± Z × √(CVi² + CVa²) × set point   （Z=1.96 → 双侧 95%）
//     它回答：**「这个人自己的正常范围」**——比群体区间窄，能更早发现「对别人正常、对他异常」。
//
// 趋势评分（TrendScore）：把「连续 N 次结果」压成一个 0~100 的「趋势异常分」：
//   用 Mann-Kendall 的符号趋势（单调性）+ 相对变化幅度 + 相对个体化区间的位置，合成一个可解释分数。
//   用于「多次复查，值在缓慢爬升」这类——单看每次都不超参考范围，但趋势已经不对。

///|
/// 个体化参考区间（PRI）结果。
#derive(Debug, Eq)
pub(all) struct PriResult {
  center : Double // 设定点（历史均值/EWMA）
  low : Double // 个体化下限
  high : Double // 个体化上限
  n : Int32 // 历史样本数
  note : String
}

///|
/// 个体化参考区间：center ± Z·√(CVi²+CVa²)·center（相对区间）。
/// 输入：历史值数组、CVa%、CVi%、Z（默认 1.96）。
/// 历史 = 至少 2 个值（否则 None）；center = 算术均值（也可用 EWMA，另函数）。
pub fn personalized_interval(
  history : Array[Double],
  cva : Double,
  cvi : Double,
  z : Double,
) -> PriResult? {
  if history.length() < 2 || cva < 0.0 || cvi < 0.0 || z <= 0.0 {
    return None
  }
  let mut sum = 0.0
  for v in history {
    if v <= 0.0 {
      return None
    }
    sum = sum + v
  }
  let center = sum / history.length().to_double()
  let rel = @math.pow(cva * cva + cvi * cvi, 0.5) / 100.0
  let hw = z * rel * center
  Some({
    center,
    low: center - hw,
    high: center + hw,
    n: history.length(),
    note: "个体化区间 = 均值 " +
    format_number(center) +
    " ± " +
    format_number(z) +
    "×√(CVa²+CVi²)·均值 → [" +
    format_number(center - hw) +
    ", " +
    format_number(center + hw) +
    "]（n=" +
    history.length().to_string() +
    "）",
  })
}

///|
/// EWMA 设定点：指数加权移动平均（alpha ∈ (0,1]），比简单均值更跟「最近」。
/// 第一次用 history[0] 初始化；之后的递推：s = alpha·x + (1-alpha)·s。
pub fn ewma_setpoint(history : Array[Double], alpha : Double) -> Double? {
  if history.length() == 0 || alpha <= 0.0 || alpha > 1.0 {
    return None
  }
  let mut s = history[0]
  for i in 1..<history.length() {
    s = alpha * history[i] + (1.0 - alpha) * s
  }
  Some(s)
}

///|
/// 判断「当前值」是否在**个体化区间**外（超出 PRI）——比群体区间更敏感。
/// 返回 "low" / "high" / "in"；无法计算 → None。
pub fn pri_verdict(
  current : Double,
  history : Array[Double],
  cva : Double,
  cvi : Double,
  z : Double,
) -> String? {
  match personalized_interval(history, cva, cvi, z) {
    None => None
    Some(p) =>
      if current < p.low {
        Some("low")
      } else if current > p.high {
        Some("high")
      } else {
        Some("in")
      }
  }
}

///|
/// 趋势评分（TrendScore 0~100）：把「连续 N 次结果」压成一个可解释的分数。
/// 组成：
///   - 单调性 M ∈ [0,1]：Mann-Kendall 的 S 归一化（|S| / (n(n-1)/2)）——越接近 1 越单调
///   - 幅度 A ∈ [0,1]：相对首值的总变化 / (Z·√(CVi²+CVa²))，钳到 [0,1]
///   - score = 100 × (0.5·M + 0.5·A)  —— 越接近 100 越「持续单向变化」
/// 说明：这是**启发式**（不是严格统计检验），用于提示「多次复查趋势不对」，需人工复核。
pub fn trend_score(
  series : Array[Double],
  cva : Double,
  cvi : Double,
  z : Double,
) -> Double? {
  let n = series.length()
  if n < 3 || cva < 0.0 || cvi < 0.0 || z <= 0.0 {
    return None
  }
  // Mann-Kendall 的 S：对所有 i<j 比较符号
  let mut s = 0
  for i in 0..<n {
    for j in (i + 1)..<n {
      if series[j] > series[i] {
        s = s + 1
      } else if series[j] < series[i] {
        s = s - 1
      }
    }
  }
  let pairs = n * (n - 1) / 2
  let m = if s >= 0 {
    s.to_double() / pairs.to_double()
  } else {
    -s.to_double() / pairs.to_double()
  }
  let first = series[0]
  if first <= 0.0 {
    return None
  }
  let change = (series[n - 1] - first) / first * 100.0
  let rel = @math.pow(cva * cva + cvi * cvi, 0.5)
  let denom = z * rel
  let a = if denom <= 0.0 {
    0.0
  } else {
    let raw = (if change >= 0.0 { change } else { -change }) / denom
    if raw > 1.0 {
      1.0
    } else {
      raw
    }
  }
  Some(100.0 * (0.5 * m + 0.5 * a))
}
