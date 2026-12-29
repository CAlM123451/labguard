// 六西格玛（Sigma）度量 —— 检验项目的「分析性能」评价（Westgard 的 Six Sigma）。
//
// 文献：Westgard 的 Six Sigma 体系；Crit Rev Clin Lab Sci 2023 PMID 35978530
//       「Lean and Six Sigma as continuous quality improvement frameworks in the clinical diagnostic laboratory」。
// 公式：Sigma = (TEa − |bias|) / CV
//   TEa = 允许总误差（%）；bias = 偏倚（%）；CV = 不精密度（%）。
// 判读（Westgard）：≥6 世界级；5-6 优秀；4-5 良好；3-4 临界；<3 差（需改进）。
// 还给出「该用几西格玛的质控规则」：≥6 单规则 1_3s；<4 多规则。

///|
/// Sigma 度量结果。
#derive(Debug, Eq)
pub struct SigmaResult {
  sigma : Double
  tea : Double
  bias : Double
  cv : Double
  level : String // "世界级" / "优秀" / "良好" / "临界" / "差"
  note : String
}

///|
/// 六西格玛度量：Σ = (TEa − |bias|) / CV。CV<=0 或 TEa<=0 → None。
pub fn sigma_metric(tea : Double, bias : Double, cv : Double) -> SigmaResult? {
  // 非有限（NaN/Inf）→ None（否则 NaN 会传播、Inf 会给出错误级别）
  if !tea.is_finite() || !bias.is_finite() || !cv.is_finite() {
    return None
  }
  if tea <= 0.0 || cv <= 0.0 {
    return None
  }
  let ab = if bias < 0.0 { -bias } else { bias }
  let sigma = (tea - ab) / cv
  let level = if sigma >= 6.0 {
    "世界级"
  } else if sigma >= 5.0 {
    "优秀"
  } else if sigma >= 4.0 {
    "良好"
  } else if sigma >= 3.0 {
    "临界"
  } else {
    "差"
  }
  Some({
    sigma,
    tea,
    bias,
    cv,
    level,
    note: "Σ = (TEa−|bias|)/CV = (" +
    format_number(tea) +
    "−" +
    format_number(ab) +
    ")/" +
    format_number(cv) +
    " = " +
    format_number(sigma) +
    " → " +
    level,
  })
}

///|
/// 推荐质控规则（按 Sigma 水平）：
///  ≥6 → 1_3s（单规则）；5-6 → 1_3s + 2_2s；4-5 → 多规则（1_3s/2_2s/R_4s/4_1s）；
///  3-4 → 多规则 + 更多；<3 → 不可接受（需改进方法）。
pub fn sigma_qc_rule(sigma : Double) -> String {
  // NaN/Inf 不进入阈值链：NaN 的比较恒为 false，不守卫会掉进「不可接受」被误判
  if !sigma.is_finite() {
    return "无法判定"
  }
  if sigma >= 6.0 {
    "1_3s（单规则，最简）"
  } else if sigma >= 5.0 {
    "1_3s + 2_2s"
  } else if sigma >= 4.0 {
    "多规则：1_3s / 2_2s / R_4s / 4_1s"
  } else if sigma >= 3.0 {
    "多规则 + 更严（或改进方法）"
  } else {
    "不可接受：需改进方法（提升精密度/减小偏倚）"
  }
}
