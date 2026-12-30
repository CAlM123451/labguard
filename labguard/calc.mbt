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
  if !creatinine_umol.is_finite() ||
    !age.is_finite() ||
    creatinine_umol <= 0.0 ||
    age < 18.0 ||
    age > 120.0 {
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
/// CKD-EPI 2021 胱抑素 C 公式（Inker LA, et al. NEJM 2021;385:1737-49，同源三式之一）：
/// eGFR = 133 × min(Scys/0.8, 1)^(-0.499) × max(Scys/0.8, 1)^(-1.328) × 0.996^Age × 0.932[女]
/// 输入：胱抑素 C（mg/L）、年龄（岁）、性别。
pub fn ckd_epi_2021_cys(
  cys_mg_l : Double,
  age : Double,
  sex : Sex,
) -> EgfrResult? {
  if !cys_mg_l.is_finite() ||
    !age.is_finite() ||
    cys_mg_l <= 0.0 ||
    age < 18.0 ||
    age > 120.0 {
    return None
  }
  let ratio = cys_mg_l / 0.8
  let low = if ratio < 1.0 { ratio } else { 1.0 }
  let high = if ratio > 1.0 { ratio } else { 1.0 }
  let sex_factor = match sex {
    Female => 0.932
    Male => 1.0
  }
  let egfr = 133.0 *
    @math.pow(low, -0.499) *
    @math.pow(high, -1.328) *
    @math.pow(0.996, age) *
    sex_factor
  Some({
    egfr,
    stage: egfr_stage(egfr),
    note: "CKD-EPI 2021 胱抑素 C 公式（不含种族系数）",
  })
}

///|
/// CKD-EPI 2021 肌酐-胱抑素 C 联合公式（Inker LA, et al. NEJM 2021;385:1737-49）：
/// eGFR = 135 × min(Scr/κ, 1)^α × max(Scr/κ, 1)^(-0.544)
///        × min(Scys/0.8, 1)^(-0.323) × max(Scys/0.8, 1)^(-0.778)
///        × 0.9961^Age × 0.963[女]
/// κ = 0.7（女）/ 0.9（男）；α = -0.219（女）/ -0.144（男）。
/// 输入：肌酐 μmol/L、胱抑素 C mg/L、年龄、性别。
pub fn ckd_epi_2021_cr_cys(
  creatinine_umol : Double,
  cys_mg_l : Double,
  age : Double,
  sex : Sex,
) -> EgfrResult? {
  if !creatinine_umol.is_finite() ||
    !cys_mg_l.is_finite() ||
    !age.is_finite() ||
    creatinine_umol <= 0.0 ||
    cys_mg_l <= 0.0 ||
    age < 18.0 ||
    age > 120.0 {
    return None
  }
  let scr = creatinine_umol / 88.4
  let (kappa, alpha, sex_factor) = match sex {
    Female => (0.7, -0.219, 0.963)
    Male => (0.9, -0.144, 1.0)
  }
  let r_cr = scr / kappa
  let cr_low = if r_cr < 1.0 { r_cr } else { 1.0 }
  let cr_high = if r_cr > 1.0 { r_cr } else { 1.0 }
  let r_cys = cys_mg_l / 0.8
  let cys_low = if r_cys < 1.0 { r_cys } else { 1.0 }
  let cys_high = if r_cys > 1.0 { r_cys } else { 1.0 }
  let egfr = 135.0 *
    @math.pow(cr_low, alpha) *
    @math.pow(cr_high, -0.544) *
    @math.pow(cys_low, -0.323) *
    @math.pow(cys_high, -0.778) *
    @math.pow(0.9961, age) *
    sex_factor
  Some({
    egfr,
    stage: egfr_stage(egfr),
    note: "CKD-EPI 2021 肌酐-胱抑素 C 联合公式（不含种族系数）",
  })
}

///|
/// KDIGO 2012 eGFR 分期：G1 ≥90、G2 60-89、G3a 45-59、G3b 30-44、G4 15-29、G5 <15。
pub fn egfr_stage(egfr : Double) -> String {
  if !egfr.is_finite() {
    return "无法判定"
  }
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
/// 白蛋白尿分级（KDIGO 2012/2024，UACR mg/g）：A1 <30、A2 30~300（含 300）、A3 >300。
/// 非法输入（非有限或 <0）→ None。
pub fn albuminuria_category(uacr_mg_g : Double) -> String? {
  if !uacr_mg_g.is_finite() || uacr_mg_g < 0.0 {
    return None
  }
  if uacr_mg_g < 30.0 {
    Some("A1")
  } else if uacr_mg_g <= 300.0 {
    Some("A2")
  } else {
    Some("A3")
  }
}

///|
/// CKD 预后风险分级（KDIGO「CGA」热图：eGFR G 分期 × 白蛋白尿 A 分级）：
/// - G1/G2：A1 低危、A2 中危、A3 高危
/// - G3a：A1 中危、A2 高危、A3 极高危
/// - G3b：A1 高危、A2 高危、A3 极高危
/// - G4/G5：全部极高危
/// 依据：KDIGO 2012 Clinical Practice Guideline for the Evaluation and Management of CKD
/// （Kidney Int Suppl 2013;3:1-150）及 KDIGO 2024 CKD 指南更新。
/// 任一输入非法（非有限 / 负值 / eGFR <=0）→ None。
pub fn kdigo_cga_risk(egfr : Double, uacr_mg_g : Double) -> String? {
  if !egfr.is_finite() || !uacr_mg_g.is_finite() {
    return None
  }
  if egfr <= 0.0 || uacr_mg_g < 0.0 {
    return None
  }
  // uacr 非法分支已由上面挡掉；albuminuria_category 此时必为 Some
  let a = albuminuria_category(uacr_mg_g).unwrap_or("A3")
  let risk = if egfr >= 60.0 {
    // G1 / G2
    if a == "A1" {
      "低危"
    } else if a == "A2" {
      "中危"
    } else {
      "高危"
    }
  } else if egfr >= 45.0 {
    // G3a
    if a == "A1" {
      "中危"
    } else if a == "A2" {
      "高危"
    } else {
      "极高危"
    }
  } else if egfr >= 30.0 {
    // G3b
    if a == "A3" {
      "极高危"
    } else {
      "高危"
    }
  } else {
    // G4 / G5
    "极高危"
  }
  Some(risk)
}

///|
/// 白蛋白校正钙（Payne 公式）：校正钙 = 总钙 + 0.02 × (40 − 白蛋白 g/L)。
/// 文献共识认为该公式只能粗略估计、不能替代离子钙测定（见 docs/CLINICAL.md）。
pub fn corrected_calcium(
  calcium_mmol : Double,
  albumin_g_l : Double,
) -> Double? {
  if !calcium_mmol.is_finite() ||
    !albumin_g_l.is_finite() ||
    calcium_mmol <= 0.0 ||
    albumin_g_l <= 0.0 ||
    albumin_g_l > 100.0 {
    return None
  }
  Some(calcium_mmol + 0.02 * (40.0 - albumin_g_l))
}

///|
/// 阴离子间隙（AG）= [Na⁺] − ([Cl⁻] + [HCO₃⁻])，单位 mmol/L。
pub fn anion_gap(na : Double, cl : Double, hco3 : Double) -> Double? {
  if !na.is_finite() || !cl.is_finite() || !hco3.is_finite() {
    return None
  }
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
  if !ag.is_finite() || !albumin_g_l.is_finite() {
    return None
  }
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
  if !na.is_finite() || !glucose_mmol.is_finite() || !urea_mmol.is_finite() {
    return None
  }
  if na <= 0.0 || glucose_mmol < 0.0 || urea_mmol < 0.0 {
    return None
  }
  Some(2.0 * na + glucose_mmol + urea_mmol)
}

///|
/// 有效渗透压（张力）：2 × Na⁺ + 血糖(mmol/L)。
pub fn effective_osmolarity(na : Double, glucose_mmol : Double) -> Double? {
  if !na.is_finite() || !glucose_mmol.is_finite() {
    return None
  }
  if na <= 0.0 || glucose_mmol < 0.0 {
    return None
  }
  Some(2.0 * na + glucose_mmol)
}

///|
/// 渗透压差 = 实测渗透压 − 计算渗透压（mOsm/kg），正常应 ≤ 10~20。
pub fn osmolal_gap(measured : Double, calculated : Double) -> Double? {
  if !measured.is_finite() || !calculated.is_finite() {
    return None
  }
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
  if !pao2.is_finite() || !paco2.is_finite() || !fio2.is_finite() {
    return None
  }
  if pao2 <= 0.0 || paco2 <= 0.0 || fio2 <= 0.0 || fio2 > 1.0 {
    return None
  }
  Some(fio2 * (760.0 - 47.0) - paco2 / 0.8 - pao2)
}

///|
/// 氧合指数（PaO2/FiO2，P/F ratio，mmHg）：ARDS 柏林定义用 ≤300 / ≤200 / ≤100 分级。
pub fn pf_ratio(pao2 : Double, fio2 : Double) -> Double? {
  if !pao2.is_finite() || !fio2.is_finite() {
    return None
  }
  if pao2 <= 0.0 || fio2 <= 0.0 || fio2 > 1.0 {
    return None
  }
  Some(pao2 / fio2)
}

///|
/// 由 pH 判定酸碱状态（仅描述 pH 本身，不代替血气整体判断）：
/// pH <7.35 酸血症；>7.45 碱血症；否则正常。
pub fn acid_base_status(ph : Double) -> String {
  if !ph.is_finite() {
    return "无法判定"
  }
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
  if !corrected.is_finite() {
    return "无法判定"
  }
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
  if !ph.is_finite() || !paco2.is_finite() {
    return None
  }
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
  if !ph.is_finite() || !hco3.is_finite() {
    return None
  }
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
      if !u_na.is_finite() || !u_cl.is_finite() || !u_hco3.is_finite() {
        None
      } else if u_na < 0.0 || u_cl < 0.0 || u_hco3 < 0.0 {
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
      if !u_na.is_finite() || !u_glucose.is_finite() || !u_urea.is_finite() {
        None
      } else if u_na < 0.0 || u_glucose < 0.0 || u_urea < 0.0 {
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
  if cvi_list.length() == 0 ||
    !cva.is_finite() ||
    !z.is_finite() ||
    z <= 0.0 ||
    cva < 0.0 {
    return None
  }
  let out : Array[(Double, Double)] = []
  for cvi in cvi_list {
    if !cvi.is_finite() || cvi < 0.0 {
      return None
    }
    // 此处 cva>=0、cvi>=0、z>0 已成立 → rcv_percent 必为 Some（unwrap_or 兜底，不再有不可达分支）
    let r = rcv_percent(cva, cvi, z).unwrap_or(0.0)
    out.push((cvi, r))
  }
  Some(out)
}

///|
/// 钙磷乘积（Ca × P）：总钙(mmol/L) × 无机磷(mmol/L)，单位 mmol²/L²。
/// 参考：成人体内钙磷乘积 > 4.5 mmol²/L² 提示转移性钙化风险（慢性肾病 CKD-MBD 评估常用）。
/// 注意：仅适用总钙，不用校正钙（各文献口径不一）；输入非正或非有限 → None。
pub fn calcium_phosphate_product(
  calcium_mmol : Double,
  phosphate_mmol : Double,
) -> Double? {
  if !calcium_mmol.is_finite() || !phosphate_mmol.is_finite() {
    return None
  }
  if calcium_mmol <= 0.0 || phosphate_mmol <= 0.0 {
    return None
  }
  Some(calcium_mmol * phosphate_mmol)
}

///|
/// HbA1c 单位换算：NGSP（%）→ IFCC（mmol/mol）。
/// 主方程（NGSP 认证，2008 起全球统一）：IFCC = (NGSP − 2.15) × 10.929
/// 等价写法 IFCC = 10.929 × NGSP − 23.5。输入非正或非有限 → None。
pub fn hba1c_ngsp_to_ifcc(ngsp_percent : Double) -> Double? {
  if !ngsp_percent.is_finite() || ngsp_percent <= 0.0 {
    return None
  }
  let v = (ngsp_percent - 2.15) * 10.929
  if v < 0.0 {
    None
  } else {
    Some(v)
  }
}

///|
/// HbA1c 单位换算：IFCC（mmol/mol）→ NGSP（%）。
/// 反解主方程：NGSP = IFCC / 10.929 + 2.15。输入 <0 或非有限 → None。
pub fn hba1c_ifcc_to_ngsp(ifcc_mmol_mol : Double) -> Double? {
  if !ifcc_mmol_mol.is_finite() || ifcc_mmol_mol < 0.0 {
    return None
  }
  Some(ifcc_mmol_mol / 10.929 + 2.15)
}

///|
/// Friedewald 估算 LDL-C（mmol/L）：LDL-C = TC − HDL-C − TG / 2.2。
/// 出处：Friedewald WT, Levy RI, Fredrickson DS. Clin Chem. 1972;18(6):499-502。
/// 适用边界：TG < 4.5 mmol/L（TG 过高时 VLDL-C 估算失真，公式不适用）→ 返回 None；
/// 同时要求三项输入均非负有限、TC > HDL-C（否则无法计算）。仅作估算，不替代直接测定。
pub fn ldl_friedewald(
  tc_mmol : Double,
  hdl_mmol : Double,
  tg_mmol : Double,
) -> Double? {
  if !tc_mmol.is_finite() || !hdl_mmol.is_finite() || !tg_mmol.is_finite() {
    return None
  }
  if tc_mmol <= 0.0 || hdl_mmol < 0.0 || tg_mmol < 0.0 {
    return None
  }
  if tg_mmol >= 4.5 {
    return None
  }
  let ldl = tc_mmol - hdl_mmol - tg_mmol / 2.2
  if ldl < 0.0 {
    None
  } else {
    Some(ldl)
  }
}

///|
/// 高血糖时的校正血钠（Katz 1973，mmol/L）：Na_corr = Na + 1.6 × (Glu − 5.55) / 5.55。
/// 出处：Katz MA. N Engl J Med. 1973;289(16):843-847（每升高 5.55 mmol/L 血糖，血钠约降 1.6 mmol/L）。
/// 仅在高血糖（Glu > 5.55）时校正；血糖正常/偏低时返回 None（不校正，避免偏差）。
/// 输入非法（Na ≤ 0、血糖 < 0、非有限）→ None。
pub fn corrected_sodium(na_mmol : Double, glucose_mmol : Double) -> Double? {
  if !na_mmol.is_finite() || !glucose_mmol.is_finite() {
    return None
  }
  if na_mmol <= 0.0 || glucose_mmol < 0.0 || glucose_mmol <= 5.55 {
    return None
  }
  Some(na_mmol + 1.6 * (glucose_mmol - 5.55) / 5.55)
}

///|
/// 24 小时尿蛋白定量（mg/24h）：尿蛋白浓度(mg/dL) × 24h 尿量(mL) / 100。
/// 换算：mg/dL × mL = mg/dL × 0.01 L → mg；24h 尿量 mL ÷ 100 = dL。
/// 临床分层：<150 正常；150~<300 微量；300~<3500 明显；≥3500 肾病范围。
/// 输入：浓度 <0（或非有限）或尿量 ≤0（或非有限）→ None；浓度 0 合法（= 0 mg/24h）。
pub fn urine_protein_24h(
  concentration_mg_dl : Double,
  volume_ml : Double,
) -> Double? {
  if !concentration_mg_dl.is_finite() || !volume_ml.is_finite() {
    return None
  }
  if concentration_mg_dl < 0.0 || volume_ml <= 0.0 {
    return None
  }
  Some(concentration_mg_dl * volume_ml / 100.0)
}

///|
/// 24h 尿蛋白定量分层（按 24h 尿蛋白 mg/24h）。
/// <150 正常；150~<300 微量/轻度；300~<3500 明显蛋白尿；≥3500 肾病范围。
/// 非有限（NaN/Inf）→ 「无法判定」（否则 NaN 会掉进 else 被误判成「肾病范围」）。
pub fn urine_protein_grade(mg_per_24h : Double) -> String {
  if !mg_per_24h.is_finite() {
    return "无法判定"
  }
  if mg_per_24h < 150.0 {
    "正常（<150 mg/24h）"
  } else if mg_per_24h < 300.0 {
    "微量白蛋白尿范围（150~<300 mg/24h）"
  } else if mg_per_24h < 3500.0 {
    "明显蛋白尿（300~<3500 mg/24h）"
  } else {
    "肾病范围蛋白尿（≥3500 mg/24h）"
  }
}
