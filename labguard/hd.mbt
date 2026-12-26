// Harrell-Davis 分位数估计（Harrell & Davis 1982, Biometrika；Navruz & Özdemir 2020 PMID 31944263）。
//
// 传统「直接取次序统计量」只用一个观测；Harrell-Davis 用「所有次序统计量的加权平均」：
//   Q_HD(p) = Σ_{i=1}^{n} w_i · X_(i)
//   w_i = I_{i/n}(a, b) − I_{(i−1)/n}(a, b),  a = p(n+1), b = (1−p)(n+1)
//   I_x(a,b) = 正则化不完全 Beta 函数。
// 优点：小样本时偏差更小、更平滑（尤其尾部 2.5%/97.5%）。
// 本模块：betai（不完全 Beta，连分数）+ hd_quantile。

///|
/// ln Γ(x)（Stirling 近似，x>0）。
fn lgamma_hd(x : Double) -> Double {
  // 小 x（<6）用递推：Γ(x) = Γ(x+1)/x → 推到 x>=6 再用 Stirling（Stirling 在 x<1 误差大）
  let mut xx = x
  let mut acc = 0.0
  while xx < 6.0 {
    acc = acc - @math.ln(xx)
    xx = xx + 1.0
  }
  let st = (xx - 0.5) * @math.ln(xx) -
    xx +
    0.9189385332046727 +
    1.0 / (12.0 * xx) -
    1.0 / (360.0 * xx * xx * xx)
  st + acc
}

///|
/// 不完全 Beta 的连分数（Numerical Recipes betacf）。
fn betacf(a : Double, b : Double, x : Double) -> Double {
  let qab = a + b
  let qap = a + 1.0
  let qam = a - 1.0
  let mut c = 1.0
  let mut d = 1.0 - qab * x / qap
  d = 1.0 / d
  let mut h = d
  for m in 1..<=200 {
    let mf = m.to_double()
    let m2 = 2.0 * mf
    // even step
    let aa = mf * (b - mf) * x / ((qam + m2) * (a + m2))
    d = 1.0 + aa * d
    c = 1.0 + aa / c
    d = 1.0 / d
    h = h * d * c
    // odd step
    let aa2 = -(a + mf) * (qab + mf) * x / ((a + m2) * (qap + m2))
    d = 1.0 + aa2 * d
    c = 1.0 + aa2 / c
    d = 1.0 / d
    let del = d * c
    h = h * del
    if (if del - 1.0 < 0.0 { -(del - 1.0) } else { del - 1.0 }) < 1.0e-12 {
      break
    }
  }
  h
}

///|
/// 正则化不完全 Beta：I_x(a,b)。x∈[0,1]；a,b>0。
fn betai(a : Double, b : Double, x : Double) -> Double {
  if x <= 0.0 {
    return 0.0
  }
  if x >= 1.0 {
    return 1.0
  }
  let bt = @math.exp(
    lgamma_hd(a + b) -
    lgamma_hd(a) -
    lgamma_hd(b) +
    a * @math.ln(x) +
    b * @math.ln(1.0 - x),
  )
  if x < (a + 1.0) / (a + b + 2.0) {
    bt * betacf(a, b, x) / a
  } else {
    1.0 - bt * betacf(b, a, 1.0 - x) / b
  }
}

///|
/// Harrell-Davis 分位数估计：p∈(0,1)；sorted 升序；n>=2。
pub fn hd_quantile(sorted : Array[Double], p : Double) -> Double? {
  let n = sorted.length()
  if n < 2 || !p.is_finite() || p <= 0.0 || p >= 1.0 {
    return None
  }
  for x in sorted {
    if !x.is_finite() {
      return None
    }
  }
  let a = p * (n.to_double() + 1.0)
  let b = (1.0 - p) * (n.to_double() + 1.0)
  let mut s = 0.0
  for i in 0..<n {
    let w = betai(a, b, (i + 1).to_double() / n.to_double()) -
      betai(a, b, i.to_double() / n.to_double())
    s = s + w * sorted[i]
  }
  Some(s)
}

///|
/// 对照：直接取次序统计量（传统非参数分位）。
pub fn order_quantile(sorted : Array[Double], p : Double) -> Double? {
  let n = sorted.length()
  if n < 1 || p <= 0.0 || p >= 1.0 {
    return None
  }
  // p∈(0,1) → idx = floor(p·n) ∈ [0, n−1] → 不需要钳位（数学上不会越界）
  let idx = (p * n.to_double()).to_int()
  Some(sorted[idx])
}
