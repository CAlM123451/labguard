// LMS 法（Cole 1992, Stat Med, PMID 1518992）：Box-Cox 偏态正态参考区间。
//
// 模型：Z = ((X/M)^L − 1) / (L·S)，Z ~ N(0,1)
//   X_p = M·(1 + L·S·Z_p)^(1/L)   （还原到第 p 百分位）
// 用途：修正「均值±1.96SD」在右偏指标（GGT/CK 等）上算出负下限的问题。
// 本实现：给定数组 → 在 L ∈ [−2,2] 网格（401 点）上最大似然 → 返回 (L,M,S,lo,hi)。

///|
/// LMS 拟合结果。
#derive(Debug, Eq)
pub struct LmsResult {
  l : Double // 偏度（Box-Cox 幂）
  m : Double // 中位
  s : Double // 变异系数
  lo : Double // 2.5% 分位
  hi : Double // 97.5% 分位
  note : String
}

///|
/// LMS 拟合：给定一组观测（全部 >0、n≥20），返回 LmsResult?。
/// 做法：L 网格 401 个（−2..2），对每个 L 算「变换后 Z 的方差」近似 S，
/// 再算对数似然（sum logφ(Z) + (L−1)·Σlog(X/M) − n·logS − n·logM），取最大。
pub fn lms_fit(xs : Array[Double]) -> LmsResult? {
  let n = xs.length()
  if n < 20 {
    return None
  }
  let mut s = 0.0
  for x in xs {
    if !x.is_finite() || x <= 0.0 {
      return None
    }
    s = s + x
  }
  // M 用中位（排序后取中点）
  let sorted = xs.copy()
  sorted.sort()
  let mid = if n % 2 == 1 {
    sorted[n / 2]
  } else {
    (sorted[n / 2 - 1] + sorted[n / 2]) / 2.0
  }
  let m = mid
  let logm = @math.ln(m)
  let mut log_ratio_sum = 0.0
  for x in xs {
    log_ratio_sum = log_ratio_sum + @math.ln(x / m)
  }
  let mut best_l = 0.0
  let mut best_s = 1.0
  let mut best_ll = -1.0e300
  let z95 = 1.959963984540054
  for li in -200..<=200 {
    let l = li.to_double() / 100.0
    // 变换 w = ((X/M)^L − 1)/L
    let mut mean_w = 0.0
    let ws : Array[Double] = []
    for x in xs {
      let r = x / m
      let w = if li == 0 { @math.ln(r) } else { (@math.pow(r, l) - 1.0) / l }
      ws.push(w)
      mean_w = mean_w + w
    }
    mean_w = mean_w / n.to_double()
    let mut var_w = 0.0
    for w in ws {
      let d = w - mean_w
      var_w = var_w + d * d
    }
    var_w = var_w / n.to_double()
    if var_w <= 1.0e-18 {
      continue
    }
    let sd = @math.pow(var_w, 0.5)
    // 对数似然：-0.5·ΣZ² − n·logS + (L−1)·Σlog(X/M) − n·logM
    let mut sum_z2 = 0.0
    for w in ws {
      let z = (w - mean_w) / sd
      sum_z2 = sum_z2 + z * z
    }
    let ll = -0.5 * sum_z2 -
      n.to_double() * @math.ln(sd) +
      (l - 1.0) * log_ratio_sum -
      n.to_double() * logm
    if ll > best_ll {
      best_ll = ll
      best_l = l
      best_s = sd
    }
  }
  // 还原 2.5% / 97.5%
  let abs_l = if best_l < 0.0 { -best_l } else { best_l }
  let lo = if abs_l < 1.0e-9 {
    m * @math.exp(-z95 * best_s)
  } else {
    m * @math.pow(1.0 + best_l * best_s * -z95, 1.0 / best_l)
  }
  let hi = if abs_l < 1.0e-9 {
    m * @math.exp(z95 * best_s)
  } else {
    m * @math.pow(1.0 + best_l * best_s * z95, 1.0 / best_l)
  }
  Some({
    l: best_l,
    m,
    s: best_s,
    lo,
    hi,
    note: "LMS: L=" +
    format_number(best_l) +
    " M=" +
    format_number(m) +
    " S=" +
    format_number(best_s) +
    " → 2.5%–97.5% = " +
    format_number(lo) +
    " – " +
    format_number(hi),
  })
}

///|
/// 「均值±1.96SD」的参考区间（对照用）：暴露偏态指标的负下限问题。
pub fn normal_interval(xs : Array[Double]) -> (Double, Double)? {
  let n = xs.length()
  if n < 2 {
    return None
  }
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
  let sd = @math.pow(ss / (n - 1).to_double(), 0.5)
  Some((m - 1.96 * sd, m + 1.96 * sd))
}
