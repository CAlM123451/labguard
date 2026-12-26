// 个体性指数（Index of Individuality, II）—— 参考区间对「个体监测」是否有效。
//
// 文献：Harris EK (1974) 「Effects of intra- and inter-individual variation on the appropriate
//       use of normal ranges」Clin Chem；PMID 34644816（GDF-15 的 II 讨论）。
// 公式：II = CVi / CVg，其中 CVg = √(CVtot² − CVi²)（个体间变异 = 总变异 − 个体内变异）
// 判读（经典阈值）：
//   II < 0.6 （低个体性）→ 群体参考区间对「个体变化监测」有用
//   II > 1.4 （高个体性）→ 需个体化参考区间（参考区间对个体监测失效）
//   II ∈ [0.6, 1.4] → 中间

///|
/// 个体性指数结果。
#derive(Debug, Eq)
pub struct IiResult {
  ii : Double // CVi / CVg
  cvi : Double
  cvge : Double // 个体间变异
  level : String // "低" / "中" / "高"
  note : String
}

///|
/// 个体性指数：给定「个体内变异 CVi」与「总变异 CVtot」（都用百分比，如 4.8 与 12.7）。
/// CVtot <= CVi 或非法 → None（无法算出个体间变异）。
pub fn index_of_individuality(cvi : Double, cvtot : Double) -> IiResult? {
  if !cvi.is_finite() || !cvtot.is_finite() {
    return None
  }
  if cvi <= 0.0 || cvtot <= 0.0 {
    return None
  }
  let cv2 = cvtot * cvtot - cvi * cvi
  if cv2 <= 0.0 {
    return None
  }
  let cvge = @math.pow(cv2, 0.5)
  let ii = cvi / cvge
  let level = if ii < 0.6 { "低" } else if ii > 1.4 { "高" } else { "中" }
  Some({
    ii,
    cvi,
    cvge,
    level,
    note: "II = CVi/CVg = " +
    format_number(cvi) +
    "/" +
    format_number(cvge) +
    " = " +
    format_number(ii) +
    " → 个体性「" +
    level +
    "」" +
    (if level == "低" {
      "（群体参考区间对个体监测有用）"
    } else if level == "高" {
      "（需个体化参考区间）"
    } else {
      "（中间）"
    }),
  })
}

///|
/// 从「总变异 SD」与「CVi%」算 CVg（%）—— CVg = √(CVtot² − CVi²)，其中 CVtot 用 SD/mean×100。
/// 输入：mean、sd（算术）、cvi（%）。非法 → None。
pub fn cvge_from_sd(mean : Double, sd : Double, cvi : Double) -> Double? {
  if !mean.is_finite() || !sd.is_finite() || !cvi.is_finite() {
    return None
  }
  if mean <= 0.0 || sd < 0.0 || cvi < 0.0 {
    return None
  }
  let cvtot = sd / mean * 100.0
  let v = cvtot * cvtot - cvi * cvi
  if v <= 0.0 {
    return None
  }
  Some(@math.pow(v, 0.5))
}
