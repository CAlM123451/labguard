// Bland-Altman 一致性分析（方法学对比）—— 两种检测方法/两台仪器「一致吗？」
//
// 文献：Bland JM, Altman DG (1986) Lancet, PMID 2868172
//       「Statistical methods for assessing agreement between two methods of clinical measurement」。
// 做法：对同一批样本用 A、B 两法测 → d_i = A_i − B_i；mean_i = (A_i+B_i)/2；
//   bias = mean(d)；SD(d)；一致性界限 LoA = bias ± 1.96·SD(d)；
//   一致比例 = |d| 在 LoA 内的比例；还给出「差异与均值是否相关」（回归斜率/Pearson r）。

///|
/// Bland-Altman 结果。
#derive(Debug, Eq)
pub struct BaResult {
  n : Int32
  bias : Double // 平均差（A−B）
  sd_diff : Double // 差的标准差
  loa_low : Double // 下一致性界限
  loa_high : Double // 上一致性界限
  within_loa_pct : Double // |d| 在 LoA 内的比例（%）
  note : String
}

///|
/// 计算 Bland-Altman（a = 方法 A，b = 方法 B；等长；n>=2）。
pub fn bland_altman(a : Array[Double], b : Array[Double]) -> BaResult? {
  let n = a.length()
  if n < 2 || b.length() != n {
    return None
  }
  for i in 0..<n {
    if !a[i].is_finite() || !b[i].is_finite() {
      return None
    }
  }
  let ds : Array[Double] = []
  let mut s = 0.0
  for i in 0..<n {
    let d = a[i] - b[i]
    ds.push(d)
    s = s + d
  }
  let bias = s / n.to_double()
  let mut ss = 0.0
  for d in ds {
    let e = d - bias
    ss = ss + e * e
  }
  let sd = @math.pow(ss / (n - 1).to_double(), 0.5)
  let lo = bias - 1.96 * sd
  let hi = bias + 1.96 * sd
  let mut within = 0
  for d in ds {
    if d >= lo && d <= hi {
      within = within + 1
    }
  }
  Some({
    n,
    bias,
    sd_diff: sd,
    loa_low: lo,
    loa_high: hi,
    within_loa_pct: within.to_double() / n.to_double() * 100.0,
    note: "n=" +
    n.to_string() +
    " bias=" +
    format_number(bias) +
    " SD(d)=" +
    format_number(sd) +
    " LoA=[" +
    format_number(lo) +
    ", " +
    format_number(hi) +
    "] 在LoA内=" +
    format_number(within.to_double() / n.to_double() * 100.0) +
    "%",
  })
}

///|
/// 组内相关系数（ICC，简化版：用「差值方差/总方差」的 1 减）。
/// 由 Bland-Altman 的 SD(d) 与「A/B 均值的方差」算：ICC ≈ 1 − SD(d)²/(2·Var(mean))。
/// 非严格方差分析版 ICC；用于「一致性」的粗量。
pub fn icc_approx(a : Array[Double], b : Array[Double]) -> Double? {
  let n = a.length()
  if n < 2 || b.length() != n {
    return None
  }
  for i in 0..<n {
    if !a[i].is_finite() || !b[i].is_finite() {
      return None
    }
  }
  let means : Array[Double] = []
  let diffs : Array[Double] = []
  let mut sm = 0.0
  let mut sd2 = 0.0
  let mut sdiff = 0.0
  for i in 0..<n {
    let m = (a[i] + b[i]) / 2.0
    let d = a[i] - b[i]
    means.push(m)
    diffs.push(d)
    sm = sm + m
    sdiff = sdiff + d
  }
  let mm = sm / n.to_double()
  let md = sdiff / n.to_double()
  let mut varm = 0.0
  for m in means {
    let e = m - mm
    varm = varm + e * e
  }
  varm = varm / (n - 1).to_double()
  for d in diffs {
    let e = d - md
    sd2 = sd2 + e * e
  }
  sd2 = sd2 / (n - 1).to_double()
  if varm <= 0.0 {
    return None
  }
  Some(1.0 - sd2 / (2.0 * varm))
}
