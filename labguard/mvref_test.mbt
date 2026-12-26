// 多变量参考区域测试（与 Python 复算对拍）。

///|
test "chi2_95：p=1 → 3.75；p=2 → 5.94；p=3 → 7.78；p<1 → None" {
  match @labguard.chi2_95(1) {
    Some(v) => assert_true(v > 3.7 && v < 3.8)
    None => fail("应返回 Some")
  }
  match @labguard.chi2_95(2) {
    Some(v) => assert_true(v > 5.9 && v < 6.0)
    None => fail("应返回 Some")
  }
  match @labguard.chi2_95(3) {
    Some(v) => assert_true(v > 7.7 && v < 7.85)
    None => fail("应返回 Some")
  }
  assert_true(@labguard.chi2_95(0) is None)
}

///|
test "inv2：[[1,0.5],[0.5,1]] 的逆；行列式<=0 → None" {
  match @labguard.inv2(1.0, 0.5, 1.0) {
    Some(((i11, i12), (i21, i22))) => {
      assert_true(i11 > 1.3 && i11 < 1.4) // 1/0.75=1.333
      assert_true(i12 < 0.0) // -0.5/0.75=-0.667
      assert_true(i21 < 0.0)
      assert_true(i22 > 1.3 && i22 < 1.4)
    }
    None => fail("应返回 Some")
  }
  assert_true(@labguard.inv2(1.0, 2.0, 1.0) is None) // det = 1-4 = -3
}

///|
test "mv_ref_2：D²=112（x=(6,150), μ=(4,140), Σ=[[1,.5],[.5,1]]）→ 超出（>5.94）" {
  match @labguard.mv_ref_2(6.0, 150.0, 4.0, 140.0, 1.0, 1.0, 0.5) {
    Some(r) => {
      assert_true(r.d2 > 111.0 && r.d2 < 113.0)
      assert_true(r.outlier)
      assert_true(r.threshold > 5.9 && r.threshold < 6.0)
    }
    None => fail("应返回 Some")
  }
  // 在参考区域内：x=(4,140)
  match @labguard.mv_ref_2(4.0, 140.0, 4.0, 140.0, 1.0, 1.0, 0.5) {
    Some(r) => {
      assert_true(r.d2 == 0.0)
      assert_false(r.outlier)
    }
    None => fail("应返回 Some")
  }
  // 奇异协方差 → None
  assert_true(@labguard.mv_ref_2(0.0, 0.0, 0.0, 0.0, 1.0, 1.0, 2.0) is None)
}

///|
test "inv3 / mv_ref_3：D²≈117.34 → 超出（>7.78）" {
  let cov : Array[Array[Double]] = [
    [1.0, 0.5, 0.2],
    [0.5, 1.0, 0.3],
    [0.2, 0.3, 1.0],
  ]
  match @labguard.mv_ref_3(6.0, 150.0, 10.0, 4.0, 140.0, 5.0, cov) {
    Some(r) => {
      assert_true(r.d2 > 116.0 && r.d2 < 119.0)
      assert_true(r.outlier)
    }
    None => fail("应返回 Some")
  }
  // 奇异矩阵 → None
  let sing : Array[Array[Double]] = [
    [1.0, 1.0, 1.0],
    [1.0, 1.0, 1.0],
    [1.0, 1.0, 1.0],
  ]
  assert_true(@labguard.mv_ref_3(0.0, 0.0, 0.0, 0.0, 0.0, 0.0, sing) is None)
  // 区域内：(4,140,5)
  match @labguard.mv_ref_3(4.0, 140.0, 5.0, 4.0, 140.0, 5.0, cov) {
    Some(r) => assert_false(r.outlier)
    None => fail("应返回 Some")
  }
}

///|
test "inv3：需要选主元交换的矩阵（对角元 0 但非奇异）→ 正确求逆" {
  // 矩阵 [[0,1,0],[1,0,0],[0,0,1]] 的逆 = 它自己（交换第 0/1 行才能消元）
  let m : Array[Array[Double]] = [
    [0.0, 1.0, 0.0],
    [1.0, 0.0, 0.0],
    [0.0, 0.0, 1.0],
  ]
  match @labguard.inv3(m) {
    Some(inv) => {
      assert_true(inv[0][1] > 0.99 && inv[0][1] < 1.01)
      assert_true(inv[1][0] > 0.99 && inv[1][0] < 1.01)
      assert_true(inv[2][2] > 0.99 && inv[2][2] < 1.01)
    }
    None => fail("应返回 Some")
  }
}

///|
test "inv3：对角元为负的矩阵（触发 abs 取负分支）" {
  let m : Array[Array[Double]] = [
    [-2.0, 0.0, 0.0],
    [0.0, 1.0, 0.0],
    [0.0, 0.0, 1.0],
  ]
  match @labguard.inv3(m) {
    Some(inv) => {
      assert_true(inv[0][0] < -0.49 && inv[0][0] > -0.51) // -0.5
      assert_true(inv[1][1] > 0.99 && inv[1][1] < 1.01)
    }
    None => fail("应返回 Some")
  }
  // 需要交换且对角元有 0 的矩阵
  let m2 : Array[Array[Double]] = [
    [0.0, 0.0, 1.0],
    [0.0, 1.0, 0.0],
    [1.0, 0.0, 0.0],
  ]
  match @labguard.inv3(m2) {
    Some(_) => ()
    None => fail("应返回 Some")
  }
}
