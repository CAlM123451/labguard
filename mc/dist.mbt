// 概率分布采样 + CDF —— 概率/统计模拟引擎的核心。
// 只依赖 Pcg32（可复现）与 core/math（exp/ln/sqrt）。
//
// 覆盖：Uniform / Normal(Box-Muller) / Exponential / Poisson(Knuth) /
//       Binomial(n<=30 直接法) / Gamma(整数形状, 求和法) / Beta(整数, 比值法)。

///|
/// 两个数的较大者（避免依赖 @math.max）。
pub fn max2(a : Double, b : Double) -> Double {
  if a > b {
    a
  } else {
    b
  }
}

///|
/// [0,1) 均匀。
pub fn sample_uniform(r : Pcg32) -> Double {
  r.next_f64()
}

///|
/// 标准正态（Box-Muller）。
pub fn sample_normal(r : Pcg32) -> Double {
  let u1 = max2(r.next_f64(), 1.0e-300)
  let u2 = r.next_f64()
  let z = @math.pow(-2.0 * @math.ln(u1), 0.5) *
    @math.cos(2.0 * 3.141592653589793 * u2)
  z
}

///|
/// 指数分布（rate λ > 0）：-ln(U)/λ。
pub fn sample_exponential(r : Pcg32, rate : Double) -> Double? {
  if rate <= 0.0 {
    return None
  }
  let u = max2(r.next_f64(), 1.0e-300)
  Some(-@math.ln(u) / rate)
}

///|
/// 泊松分布（Knuth 算法；λ>0；λ 很大时用正态近似）。
pub fn sample_poisson(r : Pcg32, lambda : Double) -> Int32? {
  if lambda < 0.0 {
    return None
  }
  if lambda == 0.0 {
    return Some(0)
  }
  if lambda > 30.0 {
    // 正态近似
    let z = sample_normal(r)
    let v = max2(lambda + @math.pow(lambda, 0.5) * z, 0.0)
    return Some(v.to_int())
  }
  let l = @math.exp(-lambda)
  let mut k = 0
  let mut p = 1.0
  while p > l {
    k = k + 1
    p = p * r.next_f64()
  }
  Some(k - 1)
}

///|
/// 二项分布（n<=30 直接法；n>30 正态近似）。
pub fn sample_binomial(r : Pcg32, n : Int32, p : Double) -> Int32? {
  if n < 0 || p < 0.0 || p > 1.0 {
    return None
  }
  if n == 0 {
    return Some(0)
  }
  if n > 30 {
    let z = sample_normal(r)
    let mean = n.to_double() * p
    let sd = @math.pow(n.to_double() * p * (1.0 - p), 0.5)
    let v = mean + sd * z
    return Some(
      if v < 0.0 {
        0
      } else if v > n.to_double() {
        n
      } else {
        v.to_int()
      },
    )
  }
  let mut c = 0
  for _ in 0..<n {
    if r.next_f64() < p {
      c = c + 1
    }
  }
  Some(c)
}

///|
/// 伽马分布（整数形状 k>=1 的求和法；rate>=1 单位）。
pub fn sample_gamma_int(r : Pcg32, k : Int32, scale : Double) -> Double? {
  if k < 1 || scale <= 0.0 {
    return None
  }
  let mut s = 0.0
  for _ in 0..<k {
    s = s + sample_exponential(r, 1.0).unwrap_or(0.0)
  }
  Some(s * scale)
}

///|
/// 标准正态的 CDF Φ(x)：0.5·(1+erf(x/√2))。
/// 用 Abramowitz-Stegun 的 erf 近似（7.1.26，误差 <1.5e-7）。
pub fn normal_cdf(x : Double) -> Double {
  // Φ(x) = 0.5·(1+erf(x/√2)) —— 注意是 x/√2，不是 x！
  let z = x / 1.4142135623730951
  let ax = if z < 0.0 { -z } else { z }
  let t = 1.0 / (1.0 + 0.3275911 * ax)
  let a1 = 0.254829592
  let a2 = -0.284496736
  let a3 = 1.421413741
  let a4 = -1.453152027
  let a5 = 1.061405429
  let poly = ((((a5 * t + a4) * t + a3) * t + a2) * t + a1) * t
  let erf = 1.0 - poly * @math.exp(-ax * ax)
  let signed = if z < 0.0 { -erf } else { erf }
  0.5 * (1.0 + signed)
}

///|
/// 正态分布的逆 CDF（分位）近似：用 Beasley-Springer-Moro 的粗算 + 一步 Newton 修正。
/// 输入 p∈(0,1)。p<=0 → None；p>=1 → None。
pub fn normal_ppf(p : Double) -> Double? {
  if p <= 0.0 || p >= 1.0 {
    return None
  }
  // 用二分法在 [-10,10] 上反求 normal_cdf(x)=p（简单可靠；不依赖外部 erf）
  let mut lo = -10.0
  let mut hi = 10.0
  for _ in 0..<60 {
    let mid = (lo + hi) / 2.0
    if normal_cdf(mid) < p {
      lo = mid
    } else {
      hi = mid
    }
  }
  Some((lo + hi) / 2.0)
}
