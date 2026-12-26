// 多变量参考区域（multivariate reference region）—— 新算法。
//
// 文献：Multivariate reference regions (Scand J Clin Lab Invest 1995, PMID 7569743)；
//       Multivariate estimation of reference ranges (AJCP 1978, PMID 645638)；
//       Comparison of Univariate and Multivariate Reference Interval Methods (2025, PMID 40530793)。
//
// 思想：单变量参考区间「各看各的」，会漏掉「每个都正常但组合起来异常」；
//   多变量参考区域用 Mahalanobis 距离 D² = (x−μ)ᵀ Σ⁻¹ (x−μ)，
//   在正态假设下 D² ~ χ²(p)（p=变量数）→ D² > χ²(p, 0.95) 判「超出多变量参考区域」。
// 本模块：2~3 维的小矩阵求逆 + χ² 分位（Wilson-Hilferty 近似）。

///|
/// 多变量参考区域结果。
#derive(Debug, Eq)
pub struct MvResult {
  d2 : Double // Mahalanobis 距离平方
  threshold : Double // χ²(p, 0.95)
  outlier : Bool // d2 > threshold
  note : String
}

///|
/// χ²(p) 的 95% 分位（Wilson-Hilferty 近似：χ²_p ≈ p·(1 − 2/(9p) + z·√(2/(9p)))³，z=1.645）。
pub fn chi2_95(p : Int32) -> Double? {
  if p < 1 {
    return None
  }
  let pp = p.to_double()
  let z = 1.6448536269514722
  let t = 1.0 - 2.0 / (9.0 * pp) + z * @math.pow(2.0 / (9.0 * pp), 0.5)
  Some(pp * t * t * t)
}

///|
/// 2×2 对称正定矩阵的逆（[[a,b],[b,d]]）。行列式 <=0 → None。
pub fn inv2(
  a : Double,
  b : Double,
  d : Double,
) -> ((Double, Double), (Double, Double))? {
  let det = a * d - b * b
  if det <= 0.0 {
    return None
  }
  Some(((d / det, -b / det), (-b / det, a / det)))
}

///|
/// 3×3 对称矩阵求逆（高斯-约当，仅用前 3 行）。奇异 → None。
pub fn inv3(m : Array[Array[Double]]) -> Array[Array[Double]]? {
  // 构造增广矩阵 [A | I]
  let a : Array[Array[Double]] = []
  for i in 0..<3 {
    let row : Array[Double] = []
    for j in 0..<3 {
      row.push(m[i][j])
    }
    for j in 0..<3 {
      row.push(if i == j { 1.0 } else { 0.0 })
    }
    a.push(row)
  }
  for col in 0..<3 {
    // 选主元
    let mut piv = col
    for r in col..<3 {
      if (if a[r][col] < 0.0 { -a[r][col] } else { a[r][col] }) >
        (if a[piv][col] < 0.0 { -a[piv][col] } else { a[piv][col] }) {
        piv = r
      }
    }
    if (if a[piv][col] < 0.0 { -a[piv][col] } else { a[piv][col] }) < 1.0e-15 {
      return None
    }
    let tmp = a[col]
    a[col] = a[piv]
    a[piv] = tmp
    let div = a[col][col]
    for j in 0..<6 {
      a[col][j] = a[col][j] / div
    }
    for r in 0..<3 {
      if r != col {
        let f = a[r][col]
        for j in 0..<6 {
          a[r][j] = a[r][j] - f * a[col][j]
        }
      }
    }
  }
  let out : Array[Array[Double]] = []
  for i in 0..<3 {
    let row : Array[Double] = []
    for j in 0..<3 {
      row.push(a[i][j + 3])
    }
    out.push(row)
  }
  Some(out)
}

///|
/// 2 变量多变量参考区域：x = (x1, x2)；μ = (m1, m2)；协方差 Σ = [[v1, c],[c, v2]]。
/// 返回 MvResult（D²、χ²(2) 95%、是否 outlier）。
pub fn mv_ref_2(
  x1 : Double,
  x2 : Double,
  m1 : Double,
  m2 : Double,
  v1 : Double,
  v2 : Double,
  cov : Double,
) -> MvResult? {
  if !x1.is_finite() ||
    !x2.is_finite() ||
    !m1.is_finite() ||
    !m2.is_finite() ||
    !v1.is_finite() ||
    !v2.is_finite() ||
    !cov.is_finite() {
    return None
  }
  match inv2(v1, cov, v2) {
    None => None
    Some(((i11, i12), (i21, i22))) => {
      let d1 = x1 - m1
      let d2_ = x2 - m2
      let d2 = d1 * (i11 * d1 + i12 * d2_) + d2_ * (i21 * d1 + i22 * d2_)
      let th = chi2_95(2).unwrap()
      Some({
        d2,
        threshold: th,
        outlier: d2 > th,
        note: "D²=" +
        format_number(d2) +
        "（阈值 χ²₂,95%=" +
        format_number(th) +
        "）" +
        (if d2 > th {
          " → 超出多变量参考区域"
        } else {
          " → 在参考区域内"
        }),
      })
    }
  }
}

///|
/// 3 变量多变量参考区域：x = (x1,x2,x3)；μ = (m1,m2,m3)；Σ 为 3×3 协方差矩阵。
pub fn mv_ref_3(
  x1 : Double,
  x2 : Double,
  x3 : Double,
  m1 : Double,
  m2 : Double,
  m3 : Double,
  cov : Array[Array[Double]],
) -> MvResult? {
  if !x1.is_finite() ||
    !x2.is_finite() ||
    !x3.is_finite() ||
    !m1.is_finite() ||
    !m2.is_finite() ||
    !m3.is_finite() {
    return None
  }
  for i in 0..<3 {
    for j in 0..<3 {
      if !cov[i][j].is_finite() {
        return None
      }
    }
  }
  match inv3(cov) {
    None => None
    Some(inv) => {
      let d1 = x1 - m1
      let d2_ = x2 - m2
      let d3 = x3 - m3
      let mut d2 = 0.0
      let ds : Array[Double] = []
      for d in [d1, d2_, d3] {
        ds.push(d)
      }
      for i in 0..<3 {
        for j in 0..<3 {
          d2 = d2 + ds[i] * inv[i][j] * ds[j]
        }
      }
      let th = chi2_95(3).unwrap()
      Some({
        d2,
        threshold: th,
        outlier: d2 > th,
        note: "D²=" +
        format_number(d2) +
        "（阈值 χ²₃,95%=" +
        format_number(th) +
        "）" +
        (if d2 > th {
          " → 超出多变量参考区域"
        } else {
          " → 在参考区域内"
        }),
      })
    }
  }
}
