// 参考限的置信区间（基于二项分布的秩法）—— CLSI EP28-A3c 要求「报告参考限的 90% 置信区间」。
//
// 原理（非参数）：
//   第 p 百分位（如 2.5%）用「排序后第 r 个观测」估计；它的置信区间是「第 l 到第 u 个次序统计量」，
//   其中 l/u 由二项分布 B(n, p) 确定：P(L <= Bin(n,p) <= U) >= 1−α。
//   这正是「n≥120」的由来：n 小 → 秩区间太宽（不确定度大）。
// 实现：用正态近似 + 二项概率精确计算（@math 无 lgamma，用迭代算 C(n,k) 的 log）。

///|
/// 参考限的置信区间结果。
#derive(Debug, Eq)
pub struct RefCi {
  p : Double // 百分位（如 0.025）
  n : Int32 // 样本量
  r_low : Int32 // 秩区间下界（1-based 次序统计量）
  r_high : Int32 // 秩区间上界
  low_val : Double // 第 r_low 个值
  high_val : Double // 第 r_high 个值
  max_prob : Double // 秩区间包含真实分位的概率（≥1−α）
  note : String
}

///|
/// ln C(n,k)（用 log-gamma 的 Stirling 近似：lgamma(x) ≈ (x−0.5)ln x − x + 0.5ln(2π) + 1/(12x)）。
fn lgamma_stirling(x : Double) -> Double {
  (x - 0.5) * @math.ln(x) - x + 0.9189385332046727 + 1.0 / (12.0 * x)
}

///|
/// ln P(Bin(n,p) = k)。
fn binom_logpmf(n : Int32, k : Int32, p : Double) -> Double {
  let lc = lgamma_stirling(n.to_double() + 1.0) -
    lgamma_stirling(k.to_double() + 1.0) -
    lgamma_stirling((n - k).to_double() + 1.0)
  lc + k.to_double() * @math.ln(p) + (n - k).to_double() * @math.ln(1.0 - p)
}

///|
/// 给定排序样本、百分位 p、置信水平 alpha（如 0.05 → 95% CI），
/// 找到「秩区间 [r_low, r_high]」使 P(Bin(n,p) ∈ [r_low−1, r_high−1]) 首次 ≥ 1−α。
/// 返回 RefCi?（n 太小/参数非法 → None）。
pub fn ref_limit_ci(
  sorted : Array[Double],
  p : Double,
  alpha : Double,
) -> RefCi? {
  let n = sorted.length()
  if n < 10 || p <= 0.0 || p >= 1.0 || alpha <= 0.0 || alpha >= 1.0 {
    return None
  }
  let target = 1.0 - alpha
  // 用正态近似给初值：r ≈ n·p ± z·√(n·p·(1−p))；但这里直接扫描秩区间（n 小，O(n) 可行）
  // 对每个 r_low（1..n），累加 Bin(n,p) 从 r_low−1 起的概率，直到 ≥ target → 得 r_high
  let mut best_l = 1
  let mut best_u = n
  let mut best_prob = 0.0
  // 中心：k0 ≈ floor(n·p)
  let k0 = (n.to_double() * p).to_int()
  for rl in 1..<=k0 {
    // 累加 prob from rl−1 to k∞ 再对称扩展
    let mut acc = 0.0
    let mut hi = rl - 1
    while hi <= n && acc < target {
      acc = acc + @math.exp(binom_logpmf(n, hi, p))
      hi = hi + 1
    }
    if acc >= target {
      let cand_u = hi - 1 // 上界（k 的最大值）
      // 区间宽度：cand_u − (rl−1)；取最窄的
      let width = cand_u - (rl - 1)
      let best_width = best_u - (best_l - 1)
      if width <= best_width {
        best_l = rl
        best_u = cand_u
        best_prob = acc
      }
    }
  }
  // 没找到有效秩区间（如 n 太小：p=0.025 时 n=20 不够）→ None
  if best_prob < target {
    return None
  }
  // 映射到 1-based 次序统计量（k = r−1 → r = k+1）
  let r_low = best_l
  // 秩区间上界不能超过 n（p 接近 1 时 best_u 可能 = n → r_high = n+1 → 钳到 n）
  let r_high = if best_u + 1 > n { n } else { best_u + 1 }
  let low_idx = r_low - 1
  let high_idx = r_high - 1
  Some({
    p,
    n,
    r_low,
    r_high,
    low_val: sorted[low_idx],
    high_val: sorted[high_idx],
    max_prob: best_prob,
    note: "p=" +
    format_number(p) +
    " n=" +
    n.to_string() +
    " → 秩区间 [" +
    r_low.to_string() +
    ", " +
    r_high.to_string() +
    "] = [" +
    format_number(sorted[low_idx]) +
    ", " +
    format_number(sorted[high_idx]) +
    "]（覆盖 " +
    format_number(best_prob * 100.0) +
    "%）",
  })
}
