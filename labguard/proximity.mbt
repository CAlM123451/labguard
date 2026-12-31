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
  if !value.is_finite() || !cva.is_finite() || !cvi.is_finite() {
    return None
  }
  if value <= 0.0 || cva < 0.0 || cvi < 0.0 {
    return None
  }
  let v = @math.pow(cva * cva + cvi * cvi, 0.5)
  if !v.is_finite() || v <= 0.0 {
    return None
  }
  // 先除以 100，避免 value*v 在最终结果仍可表示时提前溢出。
  let scale = value * (v / 100.0)
  // 有限输入的乘法仍可能溢出；不能让 Infinity 进入报告或 JSON。
  if scale.is_finite() && scale > 0.0 {
    Some(scale)
  } else {
    None
  }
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
    Some(s) =>
      if !threshold.is_finite() {
        None
      } else {
        let d = if threshold >= value {
          threshold - value
        } else {
          value - threshold
        }
        let rd = d / s
        if d.is_finite() && rd.is_finite() && rd >= 0.0 {
          Some(rd)
        } else {
          None
        }
      }
  }
}

///|
/// 标准正态上尾：Φ̄(x) = 1 − Φ(x) = 0.5·erfc(x/√2)。
/// 复用 delta.mbt 的 erf_approx（Abramowitz-Stegun 7.1.26，误差 <1.5e-7）。
fn upper_tail(x : Double) -> Double {
  // 只被 crossing_probability 以 x = RD >= 0 调用（RD=0 已在调用处特判为 1.0）
  0.5 * (1.0 - erf_approx(x / 1.4142135623730951))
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
    Some(rd) =>
      // 已在阈值上（RD=0）→ 必然越线（定义：P=1）
      if rd <= 0.0 {
        Some(1.0)
      } else {
        // k 次「离散复查」各自独立围绕当前值波动 → 至少一次越线的概率：
        //   p1 = Φ̄(RD)（单次越线概率，方向无关：高/低阈值都取尾部）
        //   P = 1 − (1 − p1)^k
        // 验证：`scripts/cps_validate.py`（1e7 次模拟，独立模型与 sim 吻合到 4 位；
        //   旧版误用「连续监测反射原理 2·Φ̄(RD/√k)」→ 偏高一倍：5.5→6.0 k=1 给 6.37%，
        //   实际 3.18%）。
        let p1 = upper_tail(rd)
        // proximity_steps 已保证 RD 有限且 >=0；k>0 时结果必在 [0,1]。
        Some(1.0 - @math.pow(1.0 - p1, k.to_double()))
      }
  }
}

///|
/// RCV 步距分级：A（RD<1，射程内）/ B（<2）/ C（<4）/ D（≥4）。
/// 说明文字含中文，便于报告直接显示。
pub fn proximity_grade(steps : Double) -> String {
  if !steps.is_finite() {
    return "无法判定"
  }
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

///|
/// 按「规则 id + 当前值」找最近的危急值阈值方向与阈值，供 CPS 使用。
/// 返回 `(阈值, 方向)`：方向 "high" 表示往高处越线， "low" 表示往低处越线；已在阈值外/无法判定 → None。
/// 覆盖当前 42 条规则中的「单阈值 / 双阈值」两类；troponin（依赖参考上限 ×5）不适用 → None。
pub fn rule_threshold(rule_id : String, value : Double) -> (Double, String)? {
  match rule_id {
    "potassium" =>
      if value < 3.0 {
        None
      } else if value > 6.0 {
        None
      } else if value >= 4.5 {
        Some((6.0, "high"))
      } else {
        Some((3.0, "low"))
      }
    "sodium" =>
      if value < 120.0 {
        None
      } else if value > 160.0 {
        None
      } else if value >= 140.0 {
        Some((160.0, "high"))
      } else {
        Some((120.0, "low"))
      }
    "glucose" =>
      if value < 2.8 {
        None
      } else if value > 22.2 {
        None
      } else if value >= 12.0 {
        Some((22.2, "high"))
      } else {
        Some((2.8, "low"))
      }
    "calcium" =>
      if value < 1.5 {
        None
      } else if value > 3.5 {
        None
      } else if value >= 2.5 {
        Some((3.5, "high"))
      } else {
        Some((1.5, "low"))
      }
    "lactate" => if value > 4.0 { None } else { Some((4.0, "high")) }
    "ammonia" => if value > 100.0 { None } else { Some((100.0, "high")) }
    "bilirubin" => if value > 342.0 { None } else { Some((342.0, "high")) }
    "ck" => if value > 1000.0 { None } else { Some((1000.0, "high")) }
    "amylase" => if value > 1000.0 { None } else { Some((1000.0, "high")) }
    "d_dimer" => if value > 10.0 { None } else { Some((10.0, "high")) }
    "fibrinogen" => if value < 0.8 { None } else { Some((0.8, "low")) }
    "wbc" =>
      if value < 2.0 {
        None
      } else if value > 30.0 {
        None
      } else if value >= 16.0 {
        Some((30.0, "high"))
      } else {
        Some((2.0, "low"))
      }
    "aptt" => if value > 150.0 { None } else { Some((150.0, "high")) }
    "ionized_calcium" =>
      if value <= 0.75 {
        None
      } else if value >= 1.65 {
        None
      } else if value >= 1.2 {
        Some((1.65, "high"))
      } else {
        Some((0.75, "low"))
      }
    "bicarbonate" =>
      if value <= 10.0 {
        None
      } else if value >= 35.0 {
        None
      } else if value >= 22.5 {
        Some((35.0, "high"))
      } else {
        Some((10.0, "low"))
      }
    "chloride" =>
      if value <= 80.0 {
        None
      } else if value >= 120.0 {
        None
      } else if value >= 100.0 {
        Some((120.0, "high"))
      } else {
        Some((80.0, "low"))
      }
    "magnesium" =>
      if value <= 0.4 {
        None
      } else if value >= 3.0 {
        None
      } else if value >= 1.7 {
        Some((3.0, "high"))
      } else {
        Some((0.4, "low"))
      }
    "alt" => if value >= 1000.0 { None } else { Some((1000.0, "high")) }
    "ast" => if value >= 1000.0 { None } else { Some((1000.0, "high")) }
    "procalcitonin" => if value >= 10.0 { None } else { Some((10.0, "high")) }
    "nt_probnp" => if value >= 1000.0 { None } else { Some((1000.0, "high")) }
    "phosphorus" =>
      if value <= 0.3 {
        None
      } else if value >= 2.58 {
        None
      } else if value >= 1.44 {
        Some((2.58, "high"))
      } else {
        Some((0.3, "low"))
      }
    "triglyceride" => if value >= 11.3 { None } else { Some((11.3, "high")) }
    "anc" => if value < 0.5 { None } else { Some((0.5, "low")) }
    // 血常规四项：危急值只有一侧（<60 / <30 / ≤2.0 / ≤20%），阈值型 CPS 也只在那一侧
    "hemoglobin" => if value < 60.0 { None } else { Some((60.0, "low")) }
    "platelet" => if value < 30.0 { None } else { Some((30.0, "low")) }
    "rbc" => if value <= 2.0 { None } else { Some((2.0, "low")) }
    "hematocrit" => if value <= 20.0 { None } else { Some((20.0, "low")) }
    _ => None
  }
}

///|
/// check 报告用的 CPS 摘要：只给「离阈值最近一侧」的步距 + 分级 + k=1 越线概率。
/// 需 rule_threshold(rule_id, value) 有值（即该规则是阈值型、且当前未越线），否则 None。
/// CVi 取文献近似值（cvi_of）；未收录 → None。
pub fn check_proximity(
  rule_id : String,
  value : Double,
  cva : Double,
  k : Int32,
) -> String? {
  match (rule_threshold(rule_id, value), cvi_of_for(rule_id)) {
    (Some(th), Some(cvi)) =>
      // 此处 value>0（rule_threshold 已保证在阈值内）、cva>=0、cvi>0、k 由调用方保证 >=1
      // → proximity_assess 必为 Some；用 Option.map 避免第二个 None 分支（不可达，会触发死代码告警）
      proximity_assess(value, th.0, cva, cvi, k).map(fn(r) { r.note })
    _ => None
  }
}

///|
/// rule_id → CVi（%），与 cvi_of（按中文名）同一套文献近似值，但按规则 id 索引。
fn cvi_of_for(rule_id : String) -> Double? {
  match rule_id {
    "potassium" => Some(4.8)
    "sodium" => Some(1.0)
    "glucose" => Some(6.0)
    "calcium" => Some(2.3)
    "lactate" => Some(8.0)
    "ammonia" => Some(8.0)
    "bilirubin" => Some(19.3)
    "ck" => Some(8.0)
    "amylase" => Some(8.0)
    "d_dimer" => Some(8.0)
    "fibrinogen" => Some(8.0)
    "wbc" => Some(11.1)
    "aptt" => Some(8.0)
    "ionized_calcium" => Some(2.3)
    "bicarbonate" => Some(8.0)
    "chloride" => Some(1.5)
    "magnesium" => Some(2.3)
    "alt" => Some(15.3)
    "ast" => Some(12.0)
    "procalcitonin" => Some(8.0)
    "nt_probnp" => Some(8.0)
    "phosphorus" => Some(8.0)
    // 甘油三酯 CVi ≈ 12%（EFLM 生物变异数据库近似）；ANC CVi ≈ 14%
    "triglyceride" => Some(12.0)
    "anc" => Some(14.0)
    // 血常规四项（与 cvi_of 的文献值一致：Hb 2.7 / PLT 9.6 / RBC 3.5 / Hct 2.7）
    "hemoglobin" => Some(2.7)
    "platelet" => Some(9.6)
    "rbc" => Some(3.5)
    "hematocrit" => Some(2.7)
    _ => None
  }
}

///|
/// 是否「近」（A/B 级：RCV 步距 < 2 步）。用于 check 报告只对「近」的项给 CPS 提示。
pub fn is_near_proximity(rule_id : String, value : Double) -> Bool {
  match (rule_threshold(rule_id, value), cvi_of_for(rule_id)) {
    (Some(th), Some(cvi)) =>
      proximity_steps(value, th.0, 1.0, cvi)
      .map(fn(rd) { rd < 2.0 })
      .unwrap_or(false)
    _ => false
  }
}
