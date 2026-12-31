// 分布拟合与「参考区间方法」的选择（DistributionFit）—— 数据驱动的新算法。
//
// 背景（CLSI C28-A3 / WS/T 402）：
//   参考区间有三种构造方法：① 非参数（百分位）；② 参数（均值±1.96·SD，假设正态）；
//   ③ 对数正态（log 后参数）。**该用哪种依赖数据分布**——正态/偏态/对数正态。
//   本模块用「偏度 + 峰度 + 正态性检验（Jarque-Bera）」判断，给出推荐方法与理由。
//
// 算法：
//   - 均值、SD、偏度 g1 = m3/m2^1.5、峰度 g2 = m4/m2² − 3（超额峰度）
//   - Jarque-Bera 统计量 JB = n/6·(g1² + g2²/4)，在正态假设下 ~ χ²(2)；
//     临界值：α=0.05 → 5.99，α=0.01 → 9.21 → 超过则拒绝正态
//   - 对数正态检验：对 ln(x) 再做一次 JB（x>0 才可）
//   - 推荐：
//       · 正态通过（JB<5.99） → "parametric"（均值±1.96SD）
//       · 正偏（g1>0.5）且 ln(x) 正态通过 → "lognormal"
//       · 否则 → "nonparametric"（百分位）
//
// 说明：这是**方法学辅助**，不直接算参考区间；用于回答「这批数据该用哪种方法」。

///|
/// 分布拟合结果。
#derive(Debug, Eq)
pub(all) struct DistFitResult {
  n : Int32
  mean : Double
  sd : Double
  skew : Double // 偏度 g1
  kurt : Double // 超额峰度 g2
  jb : Double // Jarque-Bera 统计量（原始）
  jb_log : Double // 对 ln(x) 的 JB（x>0 时；否则 -1）
  normal_ok : Bool // JB < 5.99（α=0.05）
  lognormal_ok : Bool // ln 后 JB < 5.99
  rec_method : String // "parametric" / "lognormal" / "nonparametric"
  note : String
}

///|
/// 计算均值与 SD（样本 SD，n−1）。
fn mean_sd(xs : Array[Double]) -> (Double, Double) {
  let n = xs.length()
  let mut s = 0.0
  for x in xs {
    s = s + x
  }
  let m = s / n.to_double()
  let mut ss = 0.0
  for x in xs {
    let d = x - m
    ss = ss + d * d
  }
  // 调用方保证 n>=8（且 log 后 sd 极小但不为 0）
  (m, @math.pow(ss / (n - 1).to_double(), 0.5))
}

///|
/// 偏度（g1）与超额峰度（g2），严格按中心矩 m2/m3/m4 计算。
/// 样本 SD（n−1）仅用于结果展示，不能混入 JB 的标准化矩。
fn skew_kurt(xs : Array[Double], m : Double) -> (Double, Double) {
  let n = xs.length().to_double()
  let mut s2 = 0.0
  let mut s3 = 0.0
  let mut s4 = 0.0
  for x in xs {
    let d = x - m
    let d2 = d * d
    s2 = s2 + d2
    s3 = s3 + d2 * d
    s4 = s4 + d2 * d2
  }
  let m2 = s2 / n
  let m3 = s3 / n
  let m4 = s4 / n
  (m3 / @math.pow(m2, 1.5), m4 / (m2 * m2) - 3.0)
}

///|
/// Jarque-Bera 统计量：JB = n/6·(g1² + g2²/4)。
fn jarque_bera(g1 : Double, g2 : Double, n : Int32) -> Double {
  let nn = n.to_double()
  nn / 6.0 * (g1 * g1 + g2 * g2 / 4.0)
}

///|
/// 分布拟合：判断这批数据该用哪种参考区间方法（参数/对数正态/非参数）。
/// 输入：样本（≥8 个才做）；返回 DistFitResult 或 None（太少/非法）。
pub fn distribution_fit(xs : Array[Double]) -> DistFitResult? {
  let n = xs.length()
  if n < 8 {
    return None
  }
  for x in xs {
    if !x.is_finite() {
      return None
    }
  }
  let (m, sd) = mean_sd(xs)
  if !m.is_finite() || !sd.is_finite() || sd <= 0.0 {
    return None
  }
  let (g1, g2) = skew_kurt(xs, m)
  let jb = jarque_bera(g1, g2, n)
  if !g1.is_finite() || !g2.is_finite() || !jb.is_finite() {
    return None
  }
  let normal_ok = jb < 5.99
  // 对数正态：全部 >0 才可
  let mut all_pos = true
  for x in xs {
    if x <= 0.0 {
      all_pos = false
    }
  }
  let jb_log = if all_pos {
    let logs : Array[Double] = []
    for x in xs {
      logs.push(@math.ln(x))
    }
    let (lm, _) = mean_sd(logs)
    // x>0 且原样本 sd>0（前面已判）→ log 后 sd 必 >0（单调函数；全相等的话原 sd=0 已返回 None）
    let (lg1, lg2) = skew_kurt(logs, lm)
    jarque_bera(lg1, lg2, n)
  } else {
    -1.0
  }
  let lognormal_ok = jb_log >= 0.0 && jb_log < 5.99
  let rec_method = if normal_ok {
    "parametric"
  } else if g1 > 0.5 && lognormal_ok {
    "lognormal"
  } else {
    "nonparametric"
  }
  Some({
    n,
    mean: m,
    sd,
    skew: g1,
    kurt: g2,
    jb,
    jb_log,
    normal_ok,
    lognormal_ok,
    rec_method,
    note: "n=" +
    n.to_string() +
    " 均值=" +
    format_number(m) +
    " SD=" +
    format_number(sd) +
    " 偏度=" +
    format_number(g1) +
    " 峰度=" +
    format_number(g2) +
    " JB=" +
    format_number(jb) +
    "（<5.99 正态）→ 推荐 " +
    rec_method,
  })
}
