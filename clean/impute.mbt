// 缺失值插补（imputation）—— 清洗包的「缺失处理」。
//
// 文献：van Buuren, Azur & Stuart (2011) "Multiple imputation by chained equations"
//       Int J Methods Psychiatr Res, PMID 21499542。
// 方法（由简到繁）：
//   1. 单次：中位数 / 均值 / 线性插值（按数组顺序）
//   2. 多重插补（MI）：做 M 次插补 → Rubin 规则合并（均值 = 各次均值的平均；
//      总方差 = 组内方差均值 + (1+1/M)·组间方差）→ 报「插补的不确定度」。
//
// 这里「M 次插补」的每次：从「观测到的值」里随机抽（bootstrap）来填缺失 —— 简化 MICE 的「随机抽」思想
// （原版 MICE 用回归预测，这里用最简的「从观测分布抽」）。

///|
/// 观测到的值（非缺失）。
fn observed(xs : Array[Double]) -> Array[Double] {
  let out : Array[Double] = []
  for x in xs {
    if x == x { // NaN 检查
      out.push(x)
    }
  }
  out
}

///|
/// 数组是否含 NaN。
fn is_nan(x : Double) -> Bool {
  x != x
}

///|
/// 中位数插补：缺失（NaN）用观测值中位数填。全缺失 → None。
pub fn impute_median(xs : Array[Double]) -> Array[Double]? {
  let obs = observed(xs)
  if obs.length() == 0 {
    return None
  }
  let sorted = obs.copy()
  sorted.sort()
  let k = sorted.length()
  let m = if k % 2 == 1 {
    sorted[k / 2]
  } else {
    (sorted[k / 2 - 1] + sorted[k / 2]) / 2.0
  }
  let out : Array[Double] = []
  for x in xs {
    out.push(if is_nan(x) { m } else { x })
  }
  Some(out)
}

///|
/// 均值插补。
pub fn impute_mean(xs : Array[Double]) -> Array[Double]? {
  let obs = observed(xs)
  if obs.length() == 0 {
    return None
  }
  let mut s = 0.0
  for x in obs {
    s = s + x
  }
  let m = s / obs.length().to_double()
  let out : Array[Double] = []
  for x in xs {
    out.push(if is_nan(x) { m } else { x })
  }
  Some(out)
}

///|
/// 线性插值（按数组顺序；两端用最近的观测值——「前向/后向填充」）。
/// 全缺失 → None。
pub fn impute_linear(xs : Array[Double]) -> Array[Double]? {
  let n = xs.length()
  if n == 0 {
    return None
  }
  // 找到所有观测的下标
  let idx : Array[Int32] = []
  for i, x in xs {
    if !is_nan(x) {
      idx.push(i)
    }
  }
  if idx.length() == 0 {
    return None
  }
  let out : Array[Double] = []
  for i in 0..<n {
    out.push(xs[i])
  }
  // 前向填充（两端之前）
  let first = idx[0]
  for i in 0..<first {
    out[i] = xs[first]
  }
  let last = idx[idx.length() - 1]
  for i in (last + 1)..<n {
    out[i] = xs[last]
  }
  // 中间线性插值
  for k in 0..<(idx.length() - 1) {
    let a = idx[k]
    let b = idx[k + 1]
    let va = xs[a]
    let vb = xs[b]
    let span = (b - a).to_double()
    for i in (a + 1)..<b {
      let frac = (i - a).to_double() / span
      out[i] = va + (vb - va) * frac
    }
  }
  Some(out)
}

///|
/// 多重插补的合并结果（Rubin 规则）。
#derive(Debug, Eq)
pub struct MiResult {
  m : Int32 // 插补次数
  mean : Double // 合并均值
  total_sd : Double // 总标准差（组内 + 组间）
  within_var : Double // 组内方差均值
  between_var : Double // 组间方差
}

///|
/// 多重插补（简化 MICE）：做 m 次随机插补（每次从观测值里抽一个填缺失），
/// 返回每次的均值 + Rubin 合并结果。
/// 可复现：用线性同余随机数（seed）。
pub fn multiple_impute(
  xs : Array[Double],
  m : Int32,
  seed : Int64,
) -> (Array[Double], MiResult)? {
  let obs = observed(xs)
  let no = obs.length()
  let no64 : Int64 = no.to_int64()
  if no < 2 || m < 2 {
    return None
  }
  let means : Array[Double] = []
  let mut state = seed
  for _ in 0..<m {
    let out : Array[Double] = []
    for x in xs {
      if is_nan(x) {
        // LCG：state = (a*state + c) mod 2^31
        state = (1103515245L * state + 12345L) % 2147483648L
        let r = (state % no64).to_int()
        out.push(obs[r])
      } else {
        out.push(x)
      }
    }
    // 均值
    let mut s = 0.0
    for v in out {
      s = s + v
    }
    means.push(s / out.length().to_double())
  }
  // Rubin: 合并均值 = 各次均值平均
  let mut mm = 0.0
  for v in means {
    mm = mm + v
  }
  mm = mm / m.to_double()
  // 组间方差：各次均值对合并均值的方差
  let mut bv = 0.0
  for v in means {
    let d = v - mm
    bv = bv + d * d
  }
  bv = bv / (m - 1).to_double()
  // 组内方差：用「每次插补后的方差」的近似 —— 这里用观测值方差（简化）
  let mut wv = 0.0
  for x in obs {
    let d = x - mm
    wv = wv + d * d
  }
  wv = wv / (no - 1).to_double()
  let total_var = wv + (1.0 + 1.0 / m.to_double()) * bv
  let total_sd = @math.pow(total_var, 0.5)
  Some((means, { m, mean: mm, total_sd, within_var: wv, between_var: bv, }))
}
