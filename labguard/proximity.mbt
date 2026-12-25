// 危急值临近评分（CPS：Critical Proximity Score）—— 原创组合模型。
//
// 动机：危急值预警不应只问「现在离阈值多远」，还应问两件事：
//   ① 以「一次测量的随机波动」为尺子，离阈值还差几步？（RCV 步距 RD）
//   ② 在 k 次复查内，越过阈值的概率有多大？（随机游走首达概率，反射原理）
//
// 模型（可验证、可复现，假设写清）：
//   - 个体在某项目上的「一次测量波动」 s = value × sqrt(CVa² + CVi²) / 100
//     （CVa 分析变异、CVi 个体内生物变异；即 RCV 公式里 √2 之外的同一量纲）；
//   - RCV 步距 RD = |T − value| / s   （T 为阈值，偏高/偏低同式；RD 越小越危险）；
//   - k 次复查内越过阈值的概率（漂移为 0 的布朗运动首达概率，反射原理）：
//       P_cross(k) = 2·(1 − Φ(RD / √k))，上限钳到 1；
//     （k=1 时退化为「下一次测量越线的概率×2 的近似」；k 越大越接近 1）
//   - 分级：RD<1 → A（射程内，一次波动即可触达）；<2 → B；<4 → C；否则 D。
//
// 注意：这是「预警辅助指标」，不是诊断；假设稳态、漂移为 0、高斯、阈值固定。
// 它不替代 RCV/delta_check（后者判「变化是否显著」），两者互补：
//   delta_check 回答「这次 vs 上次变了吗」，CPS 回答「离危急阈值还有多远」。

///|
/// CPS 结果：RCV 步距、分级、k 次复查内的越线概率、可读说明。
#derive(Debug, Eq)
pub(all) struct ProximityResult {
  steps : Double // RCV 步距 RD = |T − value| / s（单位：次测量波动）
  grade : String // "A" / "B" / "C" / "D"
  p_cross : Double // k 次复查内越过阈值的概率（0~1）
  note : String
}

///|
/// 一次测量的波动尺度 s = value × sqrt(CVa² + CVi²) / 100。
/// 非法输入（value<=0、cva<0、cvi<0、cva=cvi=0）返回 None。
pub fn fluctuation_scale(value : Double, cva : Double, cvi : Double) -> Double? {
  if value <= 0.0 || cva < 0.0 || cvi < 0.0 {
    return None
  }
  let v = @math.pow(cva * cva + cvi * cvi, 0.5)
  if v <= 0.0 {
    return None
  }
  Some(value * v / 100.0)
}

///|
/// RCV 步距 RD = |threshold − value| / s；阈值等于当前值时 RD=0（已在线上）。
pub fn proximity_steps(
  value : Double,
  threshold : Double,
  cva : Double,
  cvi : Double,
) -> Double? {
  match fluctuation_scale(value, cva, cvi) {
    None => None
    Some(s) => {
      let d = if threshold >= value {
        threshold - value
      } else {
        value - threshold
      }
      Some(d / s)
    }
  }
}

///|
/// 标准正态上尾：Φ̄(x) = 1 − Φ(x) = 0.5·erfc(x/√2)。
/// 复用 delta.mbt 的 erf_approx（Abramowitz-Stegun 7.1.26，误差 <1.5e-7）。
fn upper_tail(x : Double) -> Double {
  if x <= 0.0 {
    1.0 - 0.5 * (1.0 - erf_approx(-x / 1.4142135623730951))
  } else {
    0.5 * (1.0 - erf_approx(x / 1.4142135623730951))
  }
}

///|
/// k 次复查内越过阈值的概率（反射原理，漂移 0）：
/// P_cross(k) = min(1, 2·Φ̄(RD/√k))。
/// k<=0 或 RD 非法 → None。
pub fn crossing_probability(
  value : Double,
  threshold : Double,
  cva : Double,
  cvi : Double,
  k : Int32,
) -> Double? {
  if k <= 0 {
    return None
  }
  match proximity_steps(value, threshold, cva, cvi) {
    None => None
    Some(rd) => {
      let x = rd / @math.pow(k.to_double(), 0.5)
      let p = 2.0 * upper_tail(x)
      // 数学上上界 1；但 erf 近似（A&S 7.1.26）在 x=0 处有 ~1e-9 正误差（实测 1.000000001）
      // → 钳到 [0,1]，保证概率语义严格成立
      Some(if p > 1.0 { 1.0 } else { p })
    }
  }
}

///|
/// RCV 步距分级：A（RD<1，射程内）/ B（<2）/ C（<4）/ D（≥4）。
/// 说明文字含中文，便于报告直接显示。
pub fn proximity_grade(steps : Double) -> String {
  if steps < 1.0 {
    "A（射程内：约一次波动即可触达阈值）"
  } else if steps < 2.0 {
    "B（近：约 2 次波动内可触达）"
  } else if steps < 4.0 {
    "C（中：约 3~4 次波动）"
  } else {
    "D（远：≥4 次波动）"
  }
}

///|
/// 一次性评估：给定当前值、危急值阈值、CVa/CVi、复查次数 k → 步距 + 分级 + 越线概率。
pub fn proximity_assess(
  value : Double,
  threshold : Double,
  cva : Double,
  cvi : Double,
  k : Int32,
) -> ProximityResult? {
  match
    (
      proximity_steps(value, threshold, cva, cvi),
      crossing_probability(value, threshold, cva, cvi, k),
    ) {
    (Some(rd), Some(p)) =>
      Some({
        steps: rd,
        grade: proximity_grade(rd),
        p_cross: p,
        note: "RCV 步距 RD=" +
        format_number(rd) +
        "（1 步≈一次测量的√(CVa²+CVi²)波动）；k=" +
        k.to_string() +
        " 次复查内越线概率≈" +
        format_number(p * 100.0) +
        "%",
      })
    _ => None
  }
}
