// 临床派生计算的测试：参考值来自公式出处 + 边界 + 非法输入。

///|
/// 近似比较：相对误差 < 0.000001。
fn approx(a : Double, b : Double) -> Bool {
  let d = if a > b { a - b } else { b - a }
  let m = if a > b { a } else { b }
  if m == 0.0 {
    d < 0.000000001
  } else {
    d / m < 0.000001
  }
}

///|
test "CKD-EPI 2021：正常男性肌酐 80 μmol/L、40 岁" {
  let r = @labguard.ckd_epi_2021(80.0, 40.0, @labguard.Male)
  match r {
    Some(x) => {
      // 80 μmol/L = 0.905 mg/dL，男 κ=0.9 → ratio≈1.0056；
      // 142 × 1.0056^(-1.2) × 0.9938^40 ≈ 110.0（Python 独立复算 109.995）
      assert_true(x.egfr > 109.0 && x.egfr < 111.0)
      assert_true(x.stage.contains("G1"))
    }
    None => fail("应返回 Some")
  }
}

///|
test "CKD-EPI 2021：女性肌酐 80、40 岁（应低于同肌酐男性）" {
  let m = @labguard.ckd_epi_2021(80.0, 40.0, @labguard.Male)
  let f = @labguard.ckd_epi_2021(80.0, 40.0, @labguard.Female)
  match (m, f) {
    (Some(a), Some(b)) => {
      // 女性 80 μmol/L、40 岁 ≈ 82.3（Python 独立复算 82.334）
      assert_true(b.egfr < a.egfr)
      assert_true(b.egfr > 81.0 && b.egfr < 84.0)
    }
    _ => fail("应返回 Some")
  }
}

///|
test "CKD-EPI 2021：1 mg/dL 男性 40 岁 ≈ 95（与文献对照）" {
  // 87.0 μmol/L ≈ 0.984 mg/dL，男 40 岁 → 约 89~95
  let r = @labguard.ckd_epi_2021(88.4, 40.0, @labguard.Male)
  match r {
    Some(x) => assert_true(x.egfr > 85.0 && x.egfr < 100.0)
    None => fail("应返回 Some")
  }
}

///|
test "CKD-EPI 2021：肌酐越高 eGFR 越低、年龄越大 eGFR 越低" {
  let a = @labguard.ckd_epi_2021(60.0, 30.0, @labguard.Male)
  let b = @labguard.ckd_epi_2021(200.0, 30.0, @labguard.Male)
  let c = @labguard.ckd_epi_2021(60.0, 80.0, @labguard.Male)
  match (a, b, c) {
    (Some(x), Some(y), Some(z)) => {
      assert_true(x.egfr > y.egfr)
      assert_true(x.egfr > z.egfr)
    }
    _ => fail("应返回 Some")
  }
}

///|
test "CKD-EPI 2021：非法输入返回 None" {
  assert_true(@labguard.ckd_epi_2021(0.0, 40.0, @labguard.Male) is None)
  assert_true(@labguard.ckd_epi_2021(-1.0, 40.0, @labguard.Male) is None)
  assert_true(@labguard.ckd_epi_2021(80.0, 10.0, @labguard.Male) is None)
  assert_true(@labguard.ckd_epi_2021(80.0, 130.0, @labguard.Male) is None)
}

///|
test "eGFR 分期边界" {
  assert_eq(@labguard.egfr_stage(90.0), "G1（正常或偏高）")
  assert_eq(@labguard.egfr_stage(60.0), "G2（轻度下降）")
  assert_eq(@labguard.egfr_stage(45.0), "G3a（轻中度下降）")
  assert_eq(@labguard.egfr_stage(30.0), "G3b（中重度下降）")
  assert_eq(@labguard.egfr_stage(15.0), "G4（重度下降）")
  assert_eq(@labguard.egfr_stage(14.9), "G5（肾衰竭）")
}

///|
test "校正钙（Payne）：白蛋白 40 g/L 时等于总钙" {
  match @labguard.corrected_calcium(2.20, 40.0) {
    Some(x) => assert_true(approx(x, 2.20))
    None => fail("应返回 Some")
  }
}

///|
test "校正钙：低白蛋白时升高、高白蛋白时降低" {
  let lo = @labguard.corrected_calcium(2.20, 30.0)
  let hi = @labguard.corrected_calcium(2.20, 50.0)
  match (lo, hi) {
    (Some(a), Some(b)) => {
      // 2.20 + 0.02 × (40−30) = 2.40；2.20 + 0.02 × (40−50) = 2.00
      assert_true(approx(a, 2.40))
      assert_true(approx(b, 2.00))
    }
    _ => fail("应返回 Some")
  }
}

///|
test "校正钙：非法输入返回 None" {
  assert_true(@labguard.corrected_calcium(0.0, 40.0) is None)
  assert_true(@labguard.corrected_calcium(2.2, 0.0) is None)
  assert_true(@labguard.corrected_calcium(2.2, 200.0) is None)
}

///|
test "阴离子间隙 AG = Na − (Cl + HCO3)" {
  match @labguard.anion_gap(140.0, 100.0, 24.0) {
    Some(x) => assert_true(approx(x, 16.0))
    None => fail("应返回 Some")
  }
  assert_true(@labguard.anion_gap(0.0, 100.0, 24.0) is None)
  assert_true(@labguard.anion_gap(140.0, -1.0, 24.0) is None)
}

///|
test "白蛋白校正 AG（Figge）" {
  // 白蛋白 30 g/L = 3.0 g/dL → 校正 AG = AG + 2.5 × (4.4 − 3.0) = AG + 3.5
  match @labguard.albumin_corrected_anion_gap(12.0, 30.0) {
    Some(x) => assert_true(approx(x, 15.5))
    None => fail("应返回 Some")
  }
  assert_true(@labguard.albumin_corrected_anion_gap(12.0, 0.0) is None)
}

///|
test "血浆渗透压：2Na + 血糖 + 尿素" {
  // 140×2 + 5.5 + 5.0 = 290.5 mOsm/kg（正常范围 275~295）
  match @labguard.plasma_osmolarity(140.0, 5.5, 5.0) {
    Some(x) => assert_true(approx(x, 290.5))
    None => fail("应返回 Some")
  }
  assert_true(@labguard.plasma_osmolarity(0.0, 5.0, 5.0) is None)
}

///|
test "有效渗透压（张力）= 2Na + 血糖" {
  match @labguard.effective_osmolarity(140.0, 5.5) {
    Some(x) => assert_true(approx(x, 285.5))
    None => fail("应返回 Some")
  }
}

///|
test "渗透压差 = 实测 − 计算" {
  match @labguard.osmolal_gap(300.0, 290.5) {
    Some(x) => assert_true(approx(x, 9.5))
    None => fail("应返回 Some")
  }
  assert_true(@labguard.osmolal_gap(0.0, 290.5) is None)
}

///|
test "A-a 梯度（海平面对照）" {
  // FiO2 0.21、PaCO2 40、PaO2 95 → 0.21×713 − 50 − 95 = 149.73 − 145 = 4.73（正常 <15~20 随年龄）
  match @labguard.aa_gradient(95.0, 40.0, 0.21) {
    Some(x) => assert_true(x > 4.0 && x < 5.5)
    None => fail("应返回 Some")
  }
  // FiO2 1.0、PaCO2 40、PaO2 300 → 713 − 50 − 300 = 363
  match @labguard.aa_gradient(300.0, 40.0, 1.0) {
    Some(x) => assert_true(approx(x, 363.0))
    None => fail("应返回 Some")
  }
  assert_true(@labguard.aa_gradient(0.0, 40.0, 0.21) is None)
  assert_true(@labguard.aa_gradient(95.0, 40.0, 1.5) is None)
}

///|
test "氧合指数 P/F" {
  // PaO2 100、FiO2 0.5 → 200（ARDS 中度）
  match @labguard.pf_ratio(100.0, 0.5) {
    Some(x) => assert_true(approx(x, 200.0))
    None => fail("应返回 Some")
  }
  assert_true(@labguard.pf_ratio(100.0, 0.0) is None)
}

///|
test "酸碱状态（由 pH）" {
  assert_eq(@labguard.acid_base_status(7.10), "酸血症")
  assert_eq(@labguard.acid_base_status(7.50), "碱血症")
  assert_eq(@labguard.acid_base_status(7.40), "酸碱度正常")
  assert_eq(@labguard.acid_base_status(7.35), "酸碱度正常")
  assert_eq(@labguard.acid_base_status(7.45), "酸碱度正常")
}

///|
test "校正钙的参考判定" {
  assert_eq(@labguard.calcium_level(2.0), "低于参考下限 2.11")
  assert_eq(@labguard.calcium_level(2.30), "在参考范围内 2.11~2.52")
  assert_eq(@labguard.calcium_level(2.80), "高于参考上限 2.52")
}

///|
test "HCO3⁻ 由 pH + PaCO2 推算（Henderson-Hasselbalch）" {
  // pH 7.40、PaCO2 40 → 24.02（Python 独立复算 24.022958）
  match @labguard.hco3_from_ph_paco2(7.40, 40.0) {
    Some(x) => assert_true(x > 23.9 && x < 24.2)
    None => fail("应返回 Some")
  }
  // pH 7.10、PaCO2 80 → 24.08（呼吸性酸中毒代偿后正常 HCO3）
  match @labguard.hco3_from_ph_paco2(7.10, 80.0) {
    Some(x) => assert_true(x > 23.9 && x < 24.3)
    None => fail("应返回 Some")
  }
  assert_true(@labguard.hco3_from_ph_paco2(6.0, 40.0) is None)
  assert_true(@labguard.hco3_from_ph_paco2(7.40, 0.0) is None)
}

///|
test "标准碱剩余 SBE（Siggaard-Andersen）" {
  // pH 7.40、HCO3 24.4 → 0（Python 复算 0.0）
  match @labguard.standard_base_excess(7.40, 24.4) {
    Some(x) => assert_true(approx(x, 0.0))
    None => fail("应返回 Some")
  }
  // pH 7.10、HCO3 24.0 → −4.503（未代偿性酸中毒）
  match @labguard.standard_base_excess(7.10, 24.0) {
    Some(x) => assert_true(x > -4.6 && x < -4.4)
    None => fail("应返回 Some")
  }
  // pH 7.48、HCO3 30.0 → 6.303（代谢性碱中毒）
  match @labguard.standard_base_excess(7.48, 30.0) {
    Some(x) => assert_true(x > 6.2 && x < 6.4)
    None => fail("应返回 Some")
  }
  assert_true(@labguard.standard_base_excess(7.40, 0.0) is None)
  assert_true(@labguard.standard_base_excess(9.0, 24.0) is None)
}

///|
test "effective_osmolarity 非法输入返回 None" {
  assert_true(@labguard.effective_osmolarity(0.0, 5.5) is None)
  assert_true(@labguard.effective_osmolarity(140.0, -1.0) is None)
}

///|
test "AG 误差传播：u = sqrt(u_na² + u_cl² + u_hco3²)" {
  // Python: sqrt(0.5²+0.3²+0.5²) = 0.76811
  match
    @labguard.anion_gap_with_uncertainty(140.0, 100.0, 24.0, 0.5, 0.3, 0.5) {
    Some((v, u)) => {
      assert_true(approx(v, 16.0))
      assert_true(u > 0.75 && u < 0.78)
    }
    None => fail("应返回 Some")
  }
  // 负的不确定度 → None
  assert_true(
    @labguard.anion_gap_with_uncertainty(140.0, 100.0, 24.0, -0.1, 0.3, 0.5)
    is None,
  )
  // 输入非法 → None
  assert_true(
    @labguard.anion_gap_with_uncertainty(0.0, 100.0, 24.0, 0.5, 0.3, 0.5)
    is None,
  )
}

///|
test "渗透压误差传播：u = sqrt((2·u_Na)² + u_Glu² + u_Urea²)" {
  // Python: sqrt(1.0²+0.1²+0.1²) = 1.00995
  match @labguard.osmolarity_with_uncertainty(140.0, 5.5, 5.0, 0.5, 0.1, 0.1) {
    Some((v, u)) => {
      assert_true(approx(v, 290.5))
      assert_true(u > 1.0 && u < 1.02)
    }
    None => fail("应返回 Some")
  }
  assert_true(
    @labguard.osmolarity_with_uncertainty(140.0, 5.5, 5.0, 0.5, -1.0, 0.1)
    is None,
  )
  assert_true(
    @labguard.osmolarity_with_uncertainty(0.0, 5.5, 5.0, 0.5, 0.1, 0.1) is None,
  )
}

///|
test "rcv_sensitivity：cvi 列表里含负数 → None（走循环内 return）" {
  let vals : Array[Double] = [2.0, -3.0]
  assert_true(@labguard.rcv_sensitivity(1.0, vals, 1.96) is None)
}

///|
test "calcium_phosphate_product：Ca 2.3 × P 1.2 = 2.76；NaN/非正 → None" {
  match @labguard.calcium_phosphate_product(2.3, 1.2) {
    Some(v) => assert_true(approx(v, 2.76))
    None => fail("应返回 Some")
  }
  // 高钙高磷：2.8 × 2.0 = 5.6 > 4.5（转移性钙化风险）
  match @labguard.calcium_phosphate_product(2.8, 2.0) {
    Some(v) => assert_true(v > 4.5)
    None => fail("应返回 Some")
  }
  assert_true(@labguard.calcium_phosphate_product(0.0, 1.2) is None)
  assert_true(@labguard.calcium_phosphate_product(2.3, -1.0) is None)
  assert_true(@labguard.calcium_phosphate_product(nan, 1.2) is None)
  assert_true(@labguard.calcium_phosphate_product(2.3, inf) is None)
}

///|
test "hba1c：NGSP ↔ IFCC 主方程（6.5% ↔ 47.5 mmol/mol；7.0% ↔ 53.0）" {
  match @labguard.hba1c_ngsp_to_ifcc(6.5) {
    Some(v) => assert_true(v > 47.0 && v < 48.0)
    None => fail("应返回 Some")
  }
  match @labguard.hba1c_ngsp_to_ifcc(7.0) {
    Some(v) => assert_true(v > 52.0 && v < 54.0)
    None => fail("应返回 Some")
  }
  // 往返：IFCC → NGSP 回到原值
  match @labguard.hba1c_ifcc_to_ngsp(48.0) {
    Some(v) => assert_true(v > 6.5 && v < 6.6)
    None => fail("应返回 Some")
  }
  assert_true(@labguard.hba1c_ngsp_to_ifcc(0.0) is None)
  assert_true(@labguard.hba1c_ngsp_to_ifcc(nan) is None)
  assert_true(@labguard.hba1c_ifcc_to_ngsp(-1.0) is None)
  assert_true(@labguard.hba1c_ifcc_to_ngsp(inf) is None)
}

///|
test "urine_protein_24h：100 mg/dL × 1500 mL = 1500 mg；分层边界" {
  match @labguard.urine_protein_24h(100.0, 1500.0) {
    Some(v) => assert_true(approx(v, 1500.0))
    None => fail("应返回 Some")
  }
  match @labguard.urine_protein_24h(100.0, 1000.0) {
    Some(v) => assert_true(approx(v, 1000.0))
    None => fail("应返回 Some")
  }
  // 边界：150 正常 / 300 明显 / 3500 肾病范围
  assert_true(@labguard.urine_protein_grade(149.9).contains("正常"))
  assert_true(@labguard.urine_protein_grade(150.0).contains("微量"))
  assert_true(@labguard.urine_protein_grade(300.0).contains("明显"))
  assert_true(@labguard.urine_protein_grade(3500.0).contains("肾病范围"))
  // 非法输入
  assert_true(@labguard.urine_protein_24h(-1.0, 1000.0) is None)
  assert_true(@labguard.urine_protein_24h(100.0, 0.0) is None)
  assert_true(@labguard.urine_protein_24h(nan, 1000.0) is None)
}

///|
test "hba1c 负值（NGSP < 2.15）→ None（换算结果为负的分支）" {
  assert_true(@labguard.hba1c_ngsp_to_ifcc(1.5) is None)
  assert_true(@labguard.hba1c_ngsp_to_ifcc(2.15) is Some(_))
  assert_true(@labguard.hba1c_ifcc_to_ngsp(0.0) is Some(_))
}

// ===== 2026-12-30：CKD-EPI 2021 胱抑素 C / 联合式 + Friedewald LDL-C + 校正血钠 + CKD CGA =====

///|
test "ckd_epi_2021_cys：女性 0.8 mg/L、40 岁 ≈ 105.59；男性同值 ≈ 113.3（Python 独立复算）" {
  match @labguard.ckd_epi_2021_cys(0.8, 40.0, @labguard.Female) {
    Some(r) => {
      assert_true(r.egfr > 105.0 && r.egfr < 106.5)
      assert_true(r.stage.contains("G1"))
    }
    None => fail("应返回 Some")
  }
  match @labguard.ckd_epi_2021_cys(0.8, 40.0, @labguard.Male) {
    Some(r) => assert_true(r.egfr > 112.5 && r.egfr < 114.5)
    None => fail("应返回 Some")
  }
  // 胱抑素 C 越高 eGFR 越低
  let a = @labguard.ckd_epi_2021_cys(0.7, 50.0, @labguard.Male)
  let b = @labguard.ckd_epi_2021_cys(2.0, 50.0, @labguard.Male)
  match (a, b) {
    (Some(x), Some(y)) => assert_true(x.egfr > y.egfr)
    _ => fail("应返回 Some")
  }
}

///|
test "ckd_epi_2021_cys：非法输入返回 None（0/-1/NaN/Inf/年龄越界）" {
  assert_true(@labguard.ckd_epi_2021_cys(0.0, 40.0, @labguard.Male) is None)
  assert_true(@labguard.ckd_epi_2021_cys(-1.0, 40.0, @labguard.Male) is None)
  assert_true(@labguard.ckd_epi_2021_cys(nan, 40.0, @labguard.Male) is None)
  assert_true(@labguard.ckd_epi_2021_cys(inf, 40.0, @labguard.Male) is None)
  assert_true(@labguard.ckd_epi_2021_cys(0.8, 17.0, @labguard.Male) is None)
  assert_true(@labguard.ckd_epi_2021_cys(0.8, 121.0, @labguard.Male) is None)
  assert_true(@labguard.ckd_epi_2021_cys(0.8, nan, @labguard.Male) is None)
}

///|
test "ckd_epi_2021_cr_cys：男 80/0.8/40 ≈ 115.12；女同值 ≈ 96.69（Python 独立复算）" {
  match @labguard.ckd_epi_2021_cr_cys(80.0, 0.8, 40.0, @labguard.Male) {
    Some(r) => {
      assert_true(r.egfr > 114.5 && r.egfr < 115.8)
      assert_true(r.stage.contains("G1"))
    }
    None => fail("应返回 Some")
  }
  match @labguard.ckd_epi_2021_cr_cys(80.0, 0.8, 40.0, @labguard.Female) {
    Some(r) => assert_true(r.egfr > 96.0 && r.egfr < 97.5)
    None => fail("应返回 Some")
  }
  // 重肾损：男 200 / 2.0 / 65 ≈ 31.09 → G3b
  match @labguard.ckd_epi_2021_cr_cys(200.0, 2.0, 65.0, @labguard.Male) {
    Some(r) => {
      assert_true(r.egfr > 30.5 && r.egfr < 31.7)
      assert_true(r.stage.contains("G3b"))
    }
    None => fail("应返回 Some")
  }
  // 女 100 / 1.5 / 70 ≈ 46.71 → G3a
  match @labguard.ckd_epi_2021_cr_cys(100.0, 1.5, 70.0, @labguard.Female) {
    Some(r) => assert_true(r.egfr > 46.0 && r.egfr < 47.5)
    None => fail("应返回 Some")
  }
}

///|
test "ckd_epi_2021_cr_cys：非法输入返回 None" {
  assert_true(
    @labguard.ckd_epi_2021_cr_cys(0.0, 0.8, 40.0, @labguard.Male) is None,
  )
  assert_true(
    @labguard.ckd_epi_2021_cr_cys(80.0, 0.0, 40.0, @labguard.Male) is None,
  )
  assert_true(
    @labguard.ckd_epi_2021_cr_cys(nan, 0.8, 40.0, @labguard.Male) is None,
  )
  assert_true(
    @labguard.ckd_epi_2021_cr_cys(80.0, inf, 40.0, @labguard.Male) is None,
  )
  assert_true(
    @labguard.ckd_epi_2021_cr_cys(80.0, 0.8, 10.0, @labguard.Male) is None,
  )
  assert_true(
    @labguard.ckd_epi_2021_cr_cys(80.0, 0.8, nan, @labguard.Male) is None,
  )
}

///|
test "ldl_friedewald：TC 5.2 / HDL 1.1 / TG 1.7 → 3.33；TG ≥4.5 不适用" {
  match @labguard.ldl_friedewald(5.2, 1.1, 1.7) {
    Some(v) => {
      // 5.2 − 1.1 − 1.7/2.2 = 3.32727...（Python 复算）
      assert_true(approx(v, 3.327272727272727))
      assert_true(approx(v, 5.2 - 1.1 - 1.7 / 2.2))
    }
    None => fail("应返回 Some")
  }
  match @labguard.ldl_friedewald(6.0, 1.2, 2.2) {
    Some(v) => assert_true(approx(v, 3.8))
    None => fail("应返回 Some")
  }
  // 边界：TG = 4.49 可算；4.5 不适用（Friedewald 适用上限）
  assert_true(@labguard.ldl_friedewald(7.0, 1.0, 4.49) is Some(_))
  assert_true(@labguard.ldl_friedewald(7.0, 1.0, 4.5) is None)
  // 结果非负；TC < HDL 时结果为负 → None
  assert_true(@labguard.ldl_friedewald(1.0, 2.0, 1.0) is None)
  // 非法输入
  assert_true(@labguard.ldl_friedewald(0.0, 1.0, 1.0) is None)
  assert_true(@labguard.ldl_friedewald(5.0, -1.0, 1.0) is None)
  assert_true(@labguard.ldl_friedewald(5.0, 1.0, -1.0) is None)
  assert_true(@labguard.ldl_friedewald(nan, 1.0, 1.0) is None)
  assert_true(@labguard.ldl_friedewald(5.0, 1.0, inf) is None)
}

///|
test "corrected_sodium（Katz）：Na 130 + 血糖 27.75 → 136.4；血糖 ≤5.55 不校正" {
  match @labguard.corrected_sodium(130.0, 27.75) {
    Some(v) => assert_true(approx(v, 136.4))
    None => fail("应返回 Some")
  }
  match @labguard.corrected_sodium(140.0, 33.3) {
    Some(v) => assert_true(approx(v, 148.0))
    None => fail("应返回 Some")
  }
  // 血糖正常/偏低 → None（不校正）
  assert_true(@labguard.corrected_sodium(140.0, 5.55) is None)
  assert_true(@labguard.corrected_sodium(140.0, 4.0) is None)
  assert_true(@labguard.corrected_sodium(140.0, 5.56) is Some(_))
  // 非法
  assert_true(@labguard.corrected_sodium(0.0, 20.0) is None)
  assert_true(@labguard.corrected_sodium(140.0, -1.0) is None)
  assert_true(@labguard.corrected_sodium(nan, 20.0) is None)
  assert_true(@labguard.corrected_sodium(140.0, inf) is None)
}

///|
test "albuminuria_category：A1 <30 / A2 30~300 / A3 >300；非法 → None" {
  assert_eq(@labguard.albuminuria_category(10.0), Some("A1"))
  assert_eq(@labguard.albuminuria_category(29.9), Some("A1"))
  assert_eq(@labguard.albuminuria_category(30.0), Some("A2"))
  assert_eq(@labguard.albuminuria_category(300.0), Some("A2"))
  assert_eq(@labguard.albuminuria_category(300.1), Some("A3"))
  assert_true(@labguard.albuminuria_category(-1.0) is None)
  assert_true(@labguard.albuminuria_category(nan) is None)
  assert_true(@labguard.albuminuria_category(inf) is None)
}

///|
test "kdigo_cga_risk：eGFR×UACR 热图（G1/G2、G3a、G3b、G4/G5 × A1/A2/A3）" {
  // G1/G2
  assert_eq(@labguard.kdigo_cga_risk(90.0, 10.0), Some("低危"))
  assert_eq(@labguard.kdigo_cga_risk(75.0, 50.0), Some("中危"))
  assert_eq(@labguard.kdigo_cga_risk(60.0, 500.0), Some("高危"))
  // G3a（45~59）
  assert_eq(@labguard.kdigo_cga_risk(45.0, 10.0), Some("中危"))
  assert_eq(@labguard.kdigo_cga_risk(50.0, 100.0), Some("高危"))
  assert_eq(@labguard.kdigo_cga_risk(59.0, 400.0), Some("极高危"))
  // G3b（30~44）
  assert_eq(@labguard.kdigo_cga_risk(30.0, 10.0), Some("高危"))
  assert_eq(@labguard.kdigo_cga_risk(44.0, 200.0), Some("高危"))
  assert_eq(@labguard.kdigo_cga_risk(40.0, 301.0), Some("极高危"))
  // G4/G5：全部极高危
  assert_eq(@labguard.kdigo_cga_risk(29.0, 5.0), Some("极高危"))
  assert_eq(@labguard.kdigo_cga_risk(10.0, 5.0), Some("极高危"))
  // 边界：eGFR 60 走 G1/G2；30 走 G3b；UACR 30 / 300 走 A2
  assert_eq(@labguard.kdigo_cga_risk(60.0, 30.0), Some("中危"))
  assert_eq(@labguard.kdigo_cga_risk(30.0, 300.0), Some("高危"))
  // 非法
  assert_true(@labguard.kdigo_cga_risk(0.0, 10.0) is None)
  assert_true(@labguard.kdigo_cga_risk(50.0, -1.0) is None)
  assert_true(@labguard.kdigo_cga_risk(nan, 10.0) is None)
  assert_true(@labguard.kdigo_cga_risk(50.0, inf) is None)
}

///|
test "ckd_epi_2021_cr_cys：低值分支（肌酐与胱抑素 C 都低于 κ/0.8，ratio<1）" {
  // 女 50 / 0.6 / 30 ≈ 132.95；男同值 ≈ 140.87（Python 复算）
  match @labguard.ckd_epi_2021_cr_cys(50.0, 0.6, 30.0, @labguard.Female) {
    Some(r) => assert_true(r.egfr > 132.0 && r.egfr < 134.0)
    None => fail("应返回 Some")
  }
  match @labguard.ckd_epi_2021_cr_cys(50.0, 0.6, 30.0, @labguard.Male) {
    Some(r) => assert_true(r.egfr > 140.0 && r.egfr < 142.0)
    None => fail("应返回 Some")
  }
}
