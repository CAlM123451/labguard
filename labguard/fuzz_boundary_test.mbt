// 边界 fuzz：NaN / Inf 输入 → 各 API 应返回 None（不再传播 NaN / 给错级别）。

///|
let nan : Double = 0.0 / 0.0

///|
let inf : Double = 1.0 / 0.0

///|
test "fuzz：sigma_metric 对 NaN/Inf → None" {
  assert_true(@labguard.sigma_metric(nan, 0.0, 1.0) is None)
  assert_true(@labguard.sigma_metric(7.5, nan, 1.5) is None)
  assert_true(@labguard.sigma_metric(inf, 0.0, 1.0) is None)
  assert_true(@labguard.sigma_metric(7.5, 2.0, inf) is None)
  // 正常输入仍工作
  assert_true(@labguard.sigma_metric(7.5, 2.0, 1.5) is Some(_))
}

///|
test "fuzz：bland_altman / icc_approx 对 NaN/Inf → None" {
  assert_true(@labguard.bland_altman([nan, 2.0], [1.0, 2.0]) is None)
  assert_true(@labguard.bland_altman([1.0, inf], [1.0, 2.0]) is None)
  assert_true(@labguard.icc_approx([nan, 2.0], [1.0, 2.0]) is None)
  assert_true(@labguard.icc_approx([1.0, 2.0], [1.0, inf]) is None)
}

///|
test "fuzz：individuality 对 NaN/Inf → None" {
  assert_true(@labguard.index_of_individuality(nan, 12.7) is None)
  assert_true(@labguard.index_of_individuality(4.8, inf) is None)
  assert_true(@labguard.cvge_from_sd(nan, 0.5, 4.8) is None)
  assert_true(@labguard.cvge_from_sd(4.0, inf, 4.8) is None)
}

///|
test "fuzz：mv_ref_2 / mv_ref_3 对 NaN/Inf → None" {
  assert_true(@labguard.mv_ref_2(nan, 1.0, 0.0, 0.0, 1.0, 1.0, 0.0) is None)
  assert_true(@labguard.mv_ref_2(1.0, 1.0, 0.0, 0.0, nan, 1.0, 0.0) is None)
  let cov : Array[Array[Double]] = [
    [1.0, 0.0, 0.0],
    [0.0, 1.0, 0.0],
    [0.0, 0.0, 1.0],
  ]
  assert_true(@labguard.mv_ref_3(nan, 0.0, 0.0, 0.0, 0.0, 0.0, cov) is None)
  let cov_nan : Array[Array[Double]] = [
    [nan, 0.0, 0.0],
    [0.0, 1.0, 0.0],
    [0.0, 0.0, 1.0],
  ]
  assert_true(@labguard.mv_ref_3(0.0, 0.0, 0.0, 0.0, 0.0, 0.0, cov_nan) is None)
}

///|
test "fuzz：lms_fit / distfit / hd_quantile / threshold_eval 对 NaN/Inf → None" {
  let xs : Array[Double] = [
    1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0, 11.0, 12.0, 13.0, 14.0, 15.0,
    16.0, 17.0, 18.0, 19.0, 20.0,
  ]
  let xs_nan : Array[Double] = [
    nan, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0, 11.0, 12.0, 13.0, 14.0, 15.0,
    16.0, 17.0, 18.0, 19.0, 20.0,
  ]
  assert_true(@labguard.lms_fit(xs_nan) is None)
  assert_true(
    @labguard.distribution_fit([inf, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0]) is None,
  )
  assert_true(@labguard.hd_quantile([nan, 2.0, 3.0], 0.5) is None)
  assert_true(@labguard.net_benefit([1.0], [2.0], 1.0, nan) is None)
  assert_true(@labguard.net_benefit_all(1, 1, inf) is None)
  // 正常仍工作
  assert_true(@labguard.lms_fit(xs) is Some(_))
  assert_true(@labguard.hd_quantile(xs, 0.5) is Some(_))
}

///|
test "fuzz：calc 各入口对 NaN/Inf → None（NaN 不再被当正常值）" {
  assert_true(@labguard.ckd_epi_2021(nan, 40.0, @labguard.Male) is None)
  assert_true(@labguard.ckd_epi_2021(80.0, nan, @labguard.Male) is None)
  assert_true(@labguard.ckd_epi_2021(inf, 40.0, @labguard.Male) is None)
  assert_true(@labguard.corrected_calcium(nan, 40.0) is None)
  assert_true(@labguard.corrected_calcium(2.2, nan) is None)
  assert_true(@labguard.anion_gap(nan, 100.0, 24.0) is None)
  assert_true(@labguard.albumin_corrected_anion_gap(nan, 40.0) is None)
  assert_true(@labguard.albumin_corrected_anion_gap(12.0, nan) is None)
  assert_true(@labguard.plasma_osmolarity(nan, 5.0, 5.0) is None)
  assert_true(@labguard.plasma_osmolarity(140.0, nan, 5.0) is None)
  assert_true(@labguard.effective_osmolarity(nan, 5.0) is None)
  assert_true(@labguard.effective_osmolarity(140.0, nan) is None)
  assert_true(@labguard.osmolal_gap(nan, 290.0) is None)
  assert_true(@labguard.aa_gradient(nan, 40.0, 0.21) is None)
  assert_true(@labguard.aa_gradient(80.0, 40.0, nan) is None)
  assert_true(@labguard.pf_ratio(nan, 0.5) is None)
  assert_true(@labguard.pf_ratio(200.0, nan) is None)
  assert_true(@labguard.hco3_from_ph_paco2(nan, 40.0) is None)
  assert_true(@labguard.hco3_from_ph_paco2(7.4, inf) is None)
  assert_true(@labguard.standard_base_excess(nan, 24.0) is None)
  assert_true(@labguard.standard_base_excess(7.4, nan) is None)
  assert_true(
    @labguard.anion_gap_with_uncertainty(140.0, 100.0, 24.0, nan, 1.0, 1.0)
    is None,
  )
  assert_true(
    @labguard.osmolarity_with_uncertainty(140.0, 5.0, 5.0, 1.0, inf, 1.0)
    is None,
  )
  assert_true(@labguard.rcv_sensitivity(nan, [2.0], 1.96) is None)
  assert_true(@labguard.rcv_sensitivity(1.0, [nan], 1.96) is None)
  assert_true(@labguard.rcv_sensitivity(1.0, [2.0], inf) is None)
}

///|
test "fuzz：acid_base_status / calcium_level 对 NaN 不再误判为「正常」" {
  assert_eq(@labguard.acid_base_status(nan), "无法判定")
  assert_eq(@labguard.acid_base_status(inf), "无法判定")
  assert_eq(@labguard.calcium_level(nan), "无法判定")
  assert_eq(@labguard.calcium_level(inf), "无法判定")
  assert_eq(@labguard.egfr_stage(nan), "无法判定")
  assert_eq(@labguard.egfr_stage(inf), "无法判定")
  assert_eq(@labguard.proximity_grade(nan), "无法判定")
  assert_eq(@labguard.proximity_grade(inf), "无法判定")
  assert_eq(@labguard.sigma_qc_rule(nan), "无法判定")
  assert_eq(@labguard.sigma_qc_rule(inf), "无法判定")
  assert_eq(@labguard.urine_protein_grade(nan), "无法判定")
  assert_eq(@labguard.urine_protein_grade(inf), "无法判定")
  // 正常值仍照旧（≥6 → 单规则；<3 → 不可接受）
  assert_eq(@labguard.sigma_qc_rule(6.5), "1_3s（单规则，最简）")
  assert_eq(
    @labguard.sigma_qc_rule(2.0),
    "不可接受：需改进方法（提升精密度/减小偏倚）",
  )
  // 正常值仍照旧
  assert_eq(@labguard.acid_base_status(7.40), "酸碱度正常")
  assert_eq(@labguard.calcium_level(2.30), "在参考范围内 2.11~2.52")
}

///|
test "fuzz：delta / proximity 各入口对 NaN/Inf → None" {
  assert_true(@labguard.rcv_percent(nan, 5.0, 1.96) is None)
  assert_true(@labguard.rcv_percent(2.0, nan, 1.96) is None)
  assert_true(@labguard.rcv_percent(2.0, 5.0, nan) is None)
  assert_true(@labguard.rcv_percent(inf, 5.0, 1.96) is None)
  assert_true(@labguard.delta_check(nan, 4.0, 2.0, 5.0, 1.96) is None)
  assert_true(@labguard.delta_check(4.0, nan, 2.0, 5.0, 1.96) is None)
  assert_true(@labguard.delta_check(4.0, 4.5, 2.0, 5.0, nan) is None)
  assert_true(@labguard.bayesian_rcv_probability(nan, 2.0, 5.0) is None)
  assert_true(@labguard.bayesian_rcv_probability(10.0, nan, 5.0) is None)
  assert_true(@labguard.bayesian_rcv_probability(inf, 2.0, 5.0) is None)
  assert_true(@labguard.fluctuation_scale(nan, 1.0, 5.0) is None)
  assert_true(@labguard.fluctuation_scale(5.0, nan, 5.0) is None)
  assert_true(@labguard.proximity_steps(5.0, nan, 1.0, 5.0) is None)
  assert_true(@labguard.proximity_steps(5.0, 6.0, nan, 5.0) is None)
  assert_true(@labguard.crossing_probability(nan, 6.0, 1.0, 5.0, 1) is None)
  assert_true(@labguard.crossing_probability(5.5, nan, 1.0, 5.0, 1) is None)
  assert_true(@labguard.proximity_assess(5.0, 6.0, nan, 5.0, 1) is None)
  // 正常仍工作
  assert_true(@labguard.rcv_percent(2.0, 5.0, 1.96) is Some(_))
  assert_true(@labguard.delta_check(4.0, 4.5, 2.0, 5.0, 1.96) is Some(_))
}
