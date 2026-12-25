// 临床派生计算：由检验值推导的临床常用指标（eGFR、校正钙、阴离子间隙、渗透压）。
//
// 所有公式均标注出处；输入不合理（如肌酐 <= 0、年龄越界）时返回 None，
// 由调用方决定如何提示，绝不"硬算"一个看似正常的数。

///|
/// 性别（仅用于含性别系数的公式）。
pub(all) enum Sex {
  Male
  Female
}

///|
/// eGFR 计算结果：CKD-EPI 2021 肌酐公式（不含种族系数）。
#derive(Debug, Eq)
pub(all) struct EgfrResult {
  egfr : Double // mL/min/1.73m²
  stage : String // KDIGO 分期 G1..G5
  note : String // 可读说明
}

///|
/// CKD-EPI 2021 肌酐公式（Inker LA, et al. NEJM 2021;385:1737-49）：
/// eGFR = 142 × min(Scr/κ, 1)^α × max(Scr/κ, 1)^(-1.200) × 0.9938^Age × 1.012[女]
/// κ = 0.7（女）/ 0.9（男）；α = -0.241（女）/ -0.302（男）。
/// 输入：肌酐 μmol/L、年龄（岁）、性别。
pub fn ckd_epi_2021(
  creatinine_umol : Double,
  age : Double,
  sex : Sex,
) -> EgfrResult? {
  if creatinine_umol <= 0.0 || age < 18.0 || age > 120.0 {
    return None
  }
  // 肌酐 μmol/L → mg/dL（1 mg/dL = 88.4 μmol/L）
  let scr = creatinine_umol / 88.4
  let kappa = match sex {
    Female => 0.7
    Male => 0.9
  }
  let alpha = match sex {
    Female => -0.241
    Male => -0.302
  }
  let ratio = scr / kappa
  let low = if ratio < 1.0 { ratio } else { 1.0 }
  let high = if ratio > 1.0 { ratio } else { 1.0 }
  let sex_factor = match sex {
    Female => 1.012
    Male => 1.0
  }
  let egfr = 142.0 *
    @math.pow(low, alpha) *
    @math.pow(high, -1.200) *
    @math.pow(0.9938, age) *
    sex_factor
  let stage = egfr_stage(egfr)
  Some({
    egfr,
    stage,
    note: "CKD-EPI 2021 肌酐公式（不含种族系数）",
  })
}

///|
/// KDIGO 2012 eGFR 分期：G1 ≥90、G2 60-89、G3a 45-59、G3b 30-44、G4 15-29、G5 <15。
pub fn egfr_stage(egfr : Double) -> String {
  if egfr >= 90.0 {
    "G1（正常或偏高）"
  } else if egfr >= 60.0 {
    "G2（轻度下降）"
  } else if egfr >= 45.0 {
    "G3a（轻中度下降）"
  } else if egfr >= 30.0 {
    "G3b（中重度下降）"
  } else if egfr >= 15.0 {
    "G4（重度下降）"
  } else {
    "G5（肾衰竭）"
  }
}

///|
/// 白蛋白校正钙（Payne 公式）：校正钙 = 总钙 + 0.02 × (40 − 白蛋白 g/L)。
/// 文献共识认为该公式只能粗略估计、不能替代离子钙测定（见 docs/CLINICAL.md）。
pub fn corrected_calcium(
  calcium_mmol : Double,
  albumin_g_l : Double,
) -> Double? {
  if calcium_mmol <= 0.0 || albumin_g_l <= 0.0 || albumin_g_l > 100.0 {
    return None
  }
  Some(calcium_mmol + 0.02 * (40.0 - albumin_g_l))
}

///|
/// 阴离子间隙（AG）= [Na⁺] − ([Cl⁻] + [HCO₃⁻])，单位 mmol/L。
pub fn anion_gap(na : Double, cl : Double, hco3 : Double) -> Double? {
  if na <= 0.0 || cl <= 0.0 || hco3 <= 0.0 {
    return None
  }
  Some(na - (cl + hco3))
}

///|
/// 白蛋白校正阴离子间隙（Figge）：校正 AG = AG + 2.5 × (4.4 − 白蛋白 g/dL)。
pub fn albumin_corrected_anion_gap(
  ag : Double,
  albumin_g_l : Double,
) -> Double? {
  if albumin_g_l <= 0.0 || albumin_g_l > 100.0 {
    return None
  }
  let alb_g_dl = albumin_g_l / 10.0
  Some(ag + 2.5 * (4.4 - alb_g_dl))
}

///|
/// 血浆计算渗透压：2 × Na⁺ + 血糖(mmol/L) + 尿素(mmol/L)（单位 mOsm/kg）。
/// 等价的 mg/dL 写法为 2×Na + Glu(mg/dL)/18 + BUN(mg/dL)/2.8。
pub fn plasma_osmolarity(
  na : Double,
  glucose_mmol : Double,
  urea_mmol : Double,
) -> Double? {
  if na <= 0.0 || glucose_mmol < 0.0 || urea_mmol < 0.0 {
    return None
  }
  Some(2.0 * na + glucose_mmol + urea_mmol)
}

///|
/// 有效渗透压（张力）：2 × Na⁺ + 血糖(mmol/L)。
pub fn effective_osmolarity(na : Double, glucose_mmol : Double) -> Double? {
  if na <= 0.0 || glucose_mmol < 0.0 {
    return None
  }
  Some(2.0 * na + glucose_mmol)
}

///|
/// 渗透压差 = 实测渗透压 − 计算渗透压（mOsm/kg），正常应 ≤ 10~20。
pub fn osmolal_gap(measured : Double, calculated : Double) -> Double? {
  if measured <= 0.0 || calculated <= 0.0 {
    return None
  }
  Some(measured - calculated)
}

///|
/// 肺泡-动脉氧分压差（A-a gradient，简化式，吸空气/海平面）：
/// P(A-a)O2 = FiO2 × (760 − 47) − PaCO2/0.8 − PaO2（mmHg）
/// FiO2 以小数表示（吸空气 0.21）；仅作呼吸科/ICU 参考，高原/吸氧时须相应调整。
pub fn aa_gradient(pao2 : Double, paco2 : Double, fio2 : Double) -> Double? {
  if pao2 <= 0.0 || paco2 <= 0.0 || fio2 <= 0.0 || fio2 > 1.0 {
    return None
  }
  Some(fio2 * (760.0 - 47.0) - paco2 / 0.8 - pao2)
}

///|
/// 氧合指数（PaO2/FiO2，P/F ratio，mmHg）：ARDS 柏林定义用 ≤300 / ≤200 / ≤100 分级。
pub fn pf_ratio(pao2 : Double, fio2 : Double) -> Double? {
  if pao2 <= 0.0 || fio2 <= 0.0 || fio2 > 1.0 {
    return None
  }
  Some(pao2 / fio2)
}

///|
/// 由 pH 判定酸碱状态（仅描述 pH 本身，不代替血气整体判断）：
/// pH <7.35 酸血症；>7.45 碱血症；否则正常。
pub fn acid_base_status(ph : Double) -> String {
  if ph < 7.35 {
    "酸血症"
  } else if ph > 7.45 {
    "碱血症"
  } else {
    "酸碱度正常"
  }
}

///|
/// 校正钙偏低/偏高参考（与危急值阈值解耦，仅给「参考范围 2.11~2.52」的判定）。
pub fn calcium_level(corrected : Double) -> String {
  if corrected < 2.11 {
    "低于参考下限 2.11"
  } else if corrected > 2.52 {
    "高于参考上限 2.52"
  } else {
    "在参考范围内 2.11~2.52"
  }
}

///|
/// 由 pH 与 PaCO2 用 Henderson-Hasselbalch 推算碳酸氢盐 HCO3⁻（mmol/L）：
/// HCO3⁻ = 0.0301 × PaCO2 × 10^(pH − 6.1)
/// 仅用于「未直接给出 HCO3⁻ 时的交叉核对」，不能替代实测值。
pub fn hco3_from_ph_paco2(ph : Double, paco2 : Double) -> Double? {
  if ph < 6.5 || ph > 8.0 || paco2 <= 0.0 || paco2 > 200.0 {
    return None
  }
  Some(0.0301 * paco2 * @math.pow(10.0, ph - 6.1))
}

///|
/// 标准碱剩余 SBE（Siggaard-Andersen，mmol/L）：
/// SBE = 0.9287 × (HCO3⁻ − 24.4 + 14.83 × (pH − 7.40))
/// 需同时给出 pH 与实测/推算 HCO3⁻；正常约 −3 ~ +3。
pub fn standard_base_excess(ph : Double, hco3 : Double) -> Double? {
  if ph < 6.5 || ph > 8.0 || hco3 <= 0.0 || hco3 > 60.0 {
    return None
  }
  Some(0.9287 * (hco3 - 24.4 + 14.83 * (ph - 7.40)))
}

///|
/// 误差传播：给组合指标的「单次测量不确定度」一个估计。
/// 模型：各输入独立、相对不确定度分别为 u_i（%），输出 y=f(x1..xn) 的相对不确定度
///   u(y) = sqrt( Σ (∂y/∂xi · xi/y)² · u_i² )   （相对形式）
/// 对 AG = Na − (Cl + HCO3)：∂AG/∂Na = 1, ∂AG/∂Cl = -1, ∂AG/∂HCO3 = -1
///   u(AG) = sqrt( (Na/AG · u_Na)² + (Cl/AG · u_Cl)² + (HCO3/AG · u_HCO3)² )
/// 输入用「绝对不确定度」（与值同单位）更直观：u_abs(y) = sqrt( Σ (∂y/∂xi · u_abs_i)² )。
/// 返回 (值, 绝对不确定度)；非法输入返回 None。
pub fn anion_gap_with_uncertainty(
  na : Double,
  cl : Double,
  hco3 : Double,
  u_na : Double,
  u_cl : Double,
  u_hco3 : Double,
) -> (Double, Double)? {
  match anion_gap(na, cl, hco3) {
    None => None
    Some(v) =>
      if u_na < 0.0 || u_cl < 0.0 || u_hco3 < 0.0 {
        None
      } else {
        // 偏导：+1, -1, -1（平方后符号无关）
        let u = @math.pow(u_na * u_na + u_cl * u_cl + u_hco3 * u_hco3, 0.5)
        Some((v, u))
      }
  }
}

///|
/// 血浆渗透压 + 误差传播：2·Na + Glu + Urea。
/// 偏导：∂/∂Na = 2, ∂/∂Glu = 1, ∂/∂Urea = 1 →
///   u(osm) = sqrt( (2·u_Na)² + u_Glu² + u_Urea² )
pub fn osmolarity_with_uncertainty(
  na : Double,
  glucose : Double,
  urea : Double,
  u_na : Double,
  u_glucose : Double,
  u_urea : Double,
) -> (Double, Double)? {
  match plasma_osmolarity(na, glucose, urea) {
    None => None
    Some(v) =>
      if u_na < 0.0 || u_glucose < 0.0 || u_urea < 0.0 {
        None
      } else {
        let a = 2.0 * u_na
        let u = @math.pow(a * a + u_glucose * u_glucose + u_urea * u_urea, 0.5)
        Some((v, u))
      }
  }
}

///|
/// CVi 敏感性分析：给定 CVa、Z 与一组 CVi（%），返回对应的 RCV 列表。
/// 用于回答「若 CVi 估计不准，RCV 会怎么变」—— 例如 CVi 从 4.0 到 6.0 时 RCV 的范围。
/// 返回 None 表示输入非法（空数组/负值/Z<=0）。
pub fn rcv_sensitivity(
  cva : Double,
  cvi_list : Array[Double],
  z : Double,
) -> Array[(Double, Double)]? {
  if cvi_list.length() == 0 || z <= 0.0 || cva < 0.0 {
    return None
  }
  let out : Array[(Double, Double)] = []
  for cvi in cvi_list {
    if cvi < 0.0 {
      return None
    }
    // 此处 cva>=0、cvi>=0、z>0 已成立 → rcv_percent 必为 Some（unwrap_or 兜底，不再有不可达分支）
    let r = rcv_percent(cva, cvi, z).unwrap_or(0.0)
    out.push((cvi, r))
  }
  Some(out)
}
