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
