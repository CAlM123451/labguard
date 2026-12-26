// 不确定度感知的 RCV（uncertainty-aware RCV）—— 新算法。
//
// 文献：Rigo-Bonnin R, et al. "Reference change values based on uncertainty models".
//       Clin Biochem. 2020;80:31-41. PMID 32243886.
//
// 经典 RCV = √2·Z·√(CVi² + CVa²)（只含「个体内变异 CVi」+「分析变异 CVa」）。
// 该文指出：还应把「测量不确定度 u」（测量结果的不确定度，含分析前/后等）纳入 →
//   RCV_u = √2·Z·√(CVi² + CVa² + u²)
//   （若 u 以「相对扩展不确定度 U_rel」给出：u = U_rel / k，k 为包含因子，通常 2）
// 结果：RCV_u 比经典 RCV 更宽 → 「变化是否显著」更保守（更少假阳性「显著」）。

///|
/// 不确定度感知的 RCV：CVi、CVa、u 都是「百分比」；Z 默认 1.96（双侧 95%）。
/// 非法（负值/Z<=0）→ None。
pub fn rcv_uncertainty(
  cvi : Double,
  cva : Double,
  u : Double,
  z : Double,
) -> Double? {
  if cvi < 0.0 || cva < 0.0 || u < 0.0 || z <= 0.0 {
    return None
  }
  Some(@math.pow(2.0, 0.5) * z * @math.pow(cvi * cvi + cva * cva + u * u, 0.5))
}

///|
/// 由「相对扩展不确定度 U_rel（%）+ 包含因子 k」→ 标准不确定度 u（%）= U_rel / k。
pub fn standard_uncertainty(u_rel : Double, k : Double) -> Double? {
  if u_rel < 0.0 || k <= 0.0 {
    return None
  }
  Some(u_rel / k)
}

///|
/// 不确定度让 RCV 变宽多少（相对比例）：(RCV_u − RCV_classic) / RCV_classic × 100%。
/// 经典 RCV 为 0（cvi=cva=0）→ None。
pub fn rcv_inflation(
  cvi : Double,
  cva : Double,
  u : Double,
  z : Double,
) -> Double? {
  match (rcv_uncertainty(cvi, cva, u, z), rcv_uncertainty(cvi, cva, 0.0, z)) {
    (Some(ru), Some(rc)) =>
      if rc <= 0.0 {
        None
      } else {
        Some((ru - rc) / rc * 100.0)
      }
    _ => None
  }
}
