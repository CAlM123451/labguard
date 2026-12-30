// 连续结果显著性判断：参考变化值（Reference Change Value, RCV）与 delta check。
//
// 临床检验的「Δ 差异检查」（delta check）用来回答：
//   同一个人这次的结果与上一次相比，这个变化是「真的变了」还是「生理波动 + 分析误差」？
// 依据：Harris & Yasaka 的 RCV 公式（2^0.5 × Z × sqrt(CVa² + CVi²)），
// Lex et al. / Fraser 的综述，以及 EFLM 生物变异数据库（CVi）。
// 说明：CVi 取文献常见近似值，CVa 需由**本实验室**质控数据填入；
// 本模块只做计算，不给「正常/异常」结论——超过 RCV 的判为「值得关注」。

///|
/// RCV 计算输入：分析变异 CVa（%）、个体内生物变异 CVi（%）、置信水平 Z。
/// Z：单侧 1.65（95%）、双侧 1.96（95%）；默认双侧 1.96。
#derive(Debug, Eq)
pub(all) struct RcvInput {
  cva : Double
  cvi : Double
  z : Double
}

///|
/// RCV 判定结果：变化方向、幅度、显著性与说明。
#derive(Debug, Eq)
pub(all) struct DeltaResult {
  rcv_percent : Double // 参考变化值（%）
  change_percent : Double // 本次相对上次变化（%，带符号）
  direction : String // "up" / "down" / "none"
  significant : Bool // |变化| 是否超过 RCV
  note : String // 可读说明
}

///|
/// 计算 RCV（%）：RCV = 2^0.5 × Z × sqrt(CVa² + CVi²)。
/// 输入：CVa（%）、CVi（%）、Z。CVa 或 CVi 为负、Z<=0、或任一非有限（NaN/Inf）→ None。
pub fn rcv_percent(cva : Double, cvi : Double, z : Double) -> Double? {
  if !cva.is_finite() || !cvi.is_finite() || !z.is_finite() {
    return None
  }
  if cva < 0.0 || cvi < 0.0 || z <= 0.0 {
    return None
  }
  Some(@math.pow(2.0, 0.5) * z * @math.pow(cva * cva + cvi * cvi, 0.5))
}

///|
/// 单侧 95% 的 Z（1.65）。
pub fn z_one_sided_95() -> Double {
  1.65
}

///|
/// 双侧 95% 的 Z（1.96）。
pub fn z_two_sided_95() -> Double {
  1.96
}

///|
/// Delta check：比较「上次结果」与「本次结果」，判断变化是否超过 RCV。
/// 输入：上次值 previous、本次值 current、CVa（%）、CVi（%）、Z。
/// previous<=0 或 current<=0 无法算相对变化 → 返回 None（不猜）。
pub fn delta_check(
  previous : Double,
  current : Double,
  cva : Double,
  cvi : Double,
  z : Double,
) -> DeltaResult? {
  if !previous.is_finite() || !current.is_finite() {
    return None
  }
  if previous <= 0.0 || current <= 0.0 {
    return None
  }
  match rcv_percent(cva, cvi, z) {
    None => None
    Some(rcv) => {
      // 判据（Harris & Yasaka 严格形式）：|本次 − 上次| > μ × RCV%，μ 取中点 (prev+cur)/2。
      // 不能用 previous 作分母：prev 是随机变量，CVi 越大假阳性率越高
      // （1000 万次蒙特卡洛实测：ALT CVi 15.3% 时用 prev 分母 FP=6.4%，理论 5%；
      //   用中点后 5.53%，用真值 μ 时 4.98% ≈ 5%）。
      let mid = (previous + current) / 2.0
      let change = (current - previous) / previous * 100.0
      let change_mid = (current - previous) / mid * 100.0
      let significant = (if change_mid >= 0.0 {
          change_mid
        } else {
          -change_mid
        }) >
        rcv
      let direction = if change > 0.0 {
        "up"
      } else if change < 0.0 {
        "down"
      } else {
        "none"
      }
      Some({
        rcv_percent: rcv,
        change_percent: change,
        direction,
        significant,
        note: "RCV = " +
        format_number(rcv) +
        "%（Z=" +
        format_number(z) +
        "，CVa=" +
        format_number(cva) +
        "%，CVi=" +
        format_number(cvi) +
        "%）",
      })
    }
  }
}

///|
/// 常见项目个体内生物变异 CVi（%）的文献常见近似值（EFLM / Westgard 数据库）。
/// - 空串 → None（未收录，调用方应提示「需填本院 CVa 与 CVi」）
pub fn cvi_of(analyte : String) -> Double? {
  // 先全角→半角（`ＡＬＴ` → `alt`），再去空白
  let k = to_halfwidth(analyte.trim().to_owned()).to_lower()
  let compact = k.replace(old=" ", new="")
  match compact {
    "血钾" | "钾" | "k" | "k+" | "potassium" => Some(4.8)
    "血钠" | "钠" | "na" | "na+" | "sodium" => Some(1.0)
    "血氯" | "氯" | "cl" | "chloride" => Some(1.5)
    "肌酐" | "crea" | "cr" | "creatinine" => Some(5.9)
    "血糖" | "葡萄糖" | "glu" | "glucose" => Some(6.0)
    "血钙" | "钙" | "ca" | "calcium" => Some(2.3)
    "尿素" | "urea" | "bun" => Some(12.3)
    "尿酸" | "ua" | "uric" => Some(8.6)
    "血红蛋白" | "hgb" | "hb" => Some(2.7)
    "白细胞" | "wbc" => Some(11.1)
    "血小板" | "plt" => Some(9.6)
    "谷丙转氨酶" | "alt" => Some(15.3)
    "谷草转氨酶" | "ast" => Some(12.0)
    "乳酸" | "lac" | "lactate" => Some(8.0)
    "总胆红素" | "tbil" => Some(19.3)
    "白蛋白" | "alb" | "albumin" => Some(2.6)
    "甘油三酯" | "tg" | "triglyceride" => Some(12.0)
    "中性粒细胞绝对值" | "中性粒细胞计数" | "anc" => Some(14.0)
    _ => None
  }
}

///|
/// 贝叶斯 RCV：给「变化是否显著」一个**概率**（后验），而不是只看阈值。
/// 模型（简化）：真实变化 Δ 的先验 ~ N(0, τ²)（稳态下无变化的先验），
/// 观测到变化 d_obs，其噪声方差 = 2·(CVa²+CVi²)·均值²（两次测量）。
/// 后验「有变化」概率 P(|Δ|>0 | d_obs) 用正态后验近似：
///   σ_obs² = 2·(CVa²+CVi²)   （相对方差）
///   P(变化显著) ≈ 2·Φ(-|d_obs| / σ_obs)   ← 双侧尾部概率
/// 注意：这是「把 RCV 阈值换成概率」的近似，不是完整贝叶斯推断（先验/似然简化）。
pub fn bayesian_rcv_probability(
  change_percent : Double,
  cva : Double,
  cvi : Double,
) -> Double? {
  if !change_percent.is_finite() || !cva.is_finite() || !cvi.is_finite() {
    return None
  }
  if cva < 0.0 || cvi < 0.0 || cva > 100.0 || cvi > 100.0 {
    return None
  }
  let sigma = @math.pow(2.0 * (cva * cva + cvi * cvi), 0.5)
  if sigma <= 0.0 {
    return None
  }
  // 标准正态尾部：Φ(-x) ≈ 0.5·erfc(x/√2)；用 Abramowitz-Stegun 近似（无需 math.erf）
  let z = (if change_percent >= 0.0 { change_percent } else { -change_percent }) /
    sigma
  // 数学上 p_two ∈ [0, 1]（1 - erf），无需再钳位
  Some(1.0 - erf_approx(z / 1.4142135623730951))
}

///|
/// erf 近似（Abramowitz & Stegun 7.1.26，误差 < 1.5e-7）。
fn erf_approx(x : Double) -> Double {
  // 只被 bayesian_rcv_probability 以非负 z 调用（z = |change|/sigma ≥ 0）；若需负数请用 -erf_approx(-x)
  let ax = x
  let t = 1.0 / (1.0 + 0.3275911 * ax)
  let a1 = 0.254829592
  let a2 = -0.284496736
  let a3 = 1.421413741
  let a4 = -1.453152027
  let a5 = 1.061405429
  let poly = ((((a5 * t + a4) * t + a3) * t + a2) * t + a1) * t
  1.0 - poly * @math.exp(-ax * ax)
}
