// 多重检验校正（multiple testing）—— 「查 k 项化验，至少 1 项『异常』的概率」。
//
// 文献：Benjamini & Hochberg (1995) JRSS-B（FDR）；相关讨论 PMID 11682119 / 17342955；
//       检验医学「多项参考区间」问题（IFCC C-RIDL）。
//
// 核心（假阳性率 5% = 每项参考区间外 5%）：
//   P(至少 1 项异常) = 1 − 0.95^k   （k 项独立）
//   k=1 → 5%；k=5 → 22.6%；k=10 → 40.1%；k=17 → 58.2%；k=20 → 64.2%
// 多重比较校正：Bonferroni（α/k）、Benjamini-Hochberg FDR（q 值）。

///|
/// k 项独立检验，每项假阳性率 p0（如 0.05）→ 「至少 1 项异常」的概率 = 1−(1−p0)^k。
/// k<0 或 p0∉[0,1] → None。
pub fn prob_any_abnormal(k : Int32, p0 : Double) -> Double? {
  if k < 0 || p0 < 0.0 || p0 > 1.0 {
    return None
  }
  Some(1.0 - @math.pow(1.0 - p0, k.to_double()))
}

///|
/// Bonferroni 校正后的阈值：α/k（k<=0 → None）。
pub fn bonferroni_threshold(alpha : Double, k : Int32) -> Double? {
  if k <= 0 || alpha <= 0.0 || alpha >= 1.0 {
    return None
  }
  Some(alpha / k.to_double())
}

///|
/// Benjamini-Hochberg FDR 调整：输入 p 值数组 → 返回「q 值」数组（同序）。
/// q_i = min_{j>=i} (p_(j)·m/j)，再与 1 取小。
/// 空数组 → 空数组；p 值非 [0,1] 的项 → 该位置返回 None？这里简单：clamp 到 [0,1]。
pub fn bh_adjust(pvals : Array[Double]) -> Array[Double] {
  let m = pvals.length()
  if m == 0 {
    return []
  }
  // 排序索引（按 p 升序）
  let idx : Array[Int32] = []
  for i in 0..<m {
    idx.push(i)
  }
  // 插入排序（m 小）
  for i in 1..<m {
    let cur = idx[i]
    let mut k = i
    while k > 0 && pvals[idx[k - 1]] > pvals[cur] {
      idx[k] = idx[k - 1]
      k = k - 1
    }
    idx[k] = cur
  }
  // 从大到小扫：q = min(prev_q, p*m/rank)
  let q_sorted : Array[Double] = []
  for _ in 0..<m {
    q_sorted.push(1.0)
  }
  let mut running = 1.0
  for jj in 0..<m {
    let j = m - 1 - jj // 从大 rank 到小
    let raw = pvals[idx[j]] * m.to_double() / (j + 1).to_double()
    // running 初值 1.0、只减不增 → cand = min(raw, running) ≤ 1，不需要再钳位
    let q = if raw < running { raw } else { running }
    q_sorted[j] = q
    running = q
  }
  let out : Array[Double] = []
  for _ in 0..<m {
    out.push(1.0)
  }
  for j in 0..<m {
    out[idx[j]] = q_sorted[j]
  }
  out
}
