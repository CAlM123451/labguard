// 蒙特卡洛 / 重采样：π 估计、积分、bootstrap 均值置信区间、置换检验。
// 全部基于 Pcg32（同种子同结果 → 可复现）。

///|
/// 蒙特卡洛估计 π：单位正方形内随机点落在圆内的比例 ×4。
/// 误差 ~ O(1/√n)；n<=0 → None。
pub fn mc_pi(r : Pcg32, n : Int32) -> Double? {
  if n <= 0 {
    return None
  }
  let mut hit = 0
  for _ in 0..<n {
    let x = r.next_f64()
    let y = r.next_f64()
    if x * x + y * y <= 1.0 {
      hit = hit + 1
    }
  }
  Some(4.0 * hit.to_double() / n.to_double())
}

///|
/// 蒙特卡洛积分 ∫_0^1 f(x) dx：n 个均匀点求平均。
/// n<=0 → None。
pub fn mc_integrate(r : Pcg32, f : (Double) -> Double, n : Int32) -> Double? {
  if n <= 0 {
    return None
  }
  let mut s = 0.0
  for _ in 0..<n {
    s = s + f(r.next_f64())
  }
  Some(s / n.to_double())
}

///|
/// bootstrap：对数组 data 重采样 B 次（每次 n 个有放回），返回 B 个均值。
/// data 为空或 B<=0 → None。
pub fn bootstrap_means(
  r : Pcg32,
  data : Array[Double],
  reps : Int32,
) -> Array[Double]? {
  let n = data.length()
  if n == 0 || reps <= 0 {
    return None
  }
  let out : Array[Double] = []
  for _ in 0..<reps {
    let mut s = 0.0
    for _ in 0..<n {
      s = s + data[r.next_int(0, n)]
    }
    out.push(s / n.to_double())
  }
  Some(out)
}

///|
/// 分位数（线性插值；p∈[0,1]）。数组为空 → None。
pub fn quantile(sorted : Array[Double], p : Double) -> Double? {
  let n = sorted.length()
  if n == 0 || p < 0.0 || p > 1.0 {
    return None
  }
  let pos = p * (n - 1).to_double()
  let lo = pos.to_int()
  let hi = if lo + 1 < n { lo + 1 } else { lo }
  let frac = pos - lo.to_double()
  Some(sorted[lo] * (1.0 - frac) + sorted[hi] * frac)
}

///|
/// 两样本置换检验：比较均值差，B 次随机重排（合并后打乱）。
/// 返回 p 值 = (|diff_perm| >= |diff_obs| 的比例)。a/b 为空或 B<=0 → None。
pub fn permutation_test(
  r : Pcg32,
  a : Array[Double],
  b : Array[Double],
  reps : Int32,
) -> Double? {
  let na = a.length()
  let nb = b.length()
  if na == 0 || nb == 0 || reps <= 0 {
    return None
  }
  let all : Array[Double] = []
  for x in a {
    all.push(x)
  }
  for x in b {
    all.push(x)
  }
  let n = all.length()
  let mut sa = 0.0
  for x in a {
    sa = sa + x
  }
  let mut sb = 0.0
  for x in b {
    sb = sb + x
  }
  let obs = sa / na.to_double() - sb / nb.to_double()
  let obs_abs = if obs < 0.0 { -obs } else { obs }
  let mut cnt = 0
  // 每次：从 all 里取 na 个不重复位置（Fisher-Yates 前 na 个）
  let buf : Array[Double] = all.copy()
  for _ in 0..<reps {
    for i in 0..<na {
      let j = r.next_int(i, n)
      let t = buf[i]
      buf[i] = buf[j]
      buf[j] = t
    }
    let mut s = 0.0
    for i in 0..<na {
      s = s + buf[i]
    }
    let d = s / na.to_double() - (sa + sb - s) / nb.to_double()
    let dabs = if d < 0.0 { -d } else { d }
    if dabs >= obs_abs {
      cnt = cnt + 1
    }
  }
  Some(cnt.to_double() / reps.to_double())
}
