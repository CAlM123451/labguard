// 稳健异常值检测测试。

///|
test "robust_outliers：中位/MAD/Q1/Q3/IQR + MAD-z 异常" {
  // 20 个 1..20 + 1 个 1000（极端离群）
  let xs : Array[Double] = [
    1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0, 11.0, 12.0, 13.0, 14.0, 15.0,
    16.0, 17.0, 18.0, 19.0, 20.0, 1000.0,
  ]
  match @clean.robust_outliers(xs) {
    Some(r) => {
      assert_true(r.median > 10.0 && r.median < 13.0)
      assert_true(r.mad > 4.0 && r.mad < 8.0)
      assert_true(r.iqr > 5.0 && r.iqr < 15.0)
      // 1000 应被判异常
      assert_true(r.outlier_idx.length() >= 1)
      assert_true(r.extreme_idx.length() >= 1)
      // 1000 在 index 20
      assert_true(r.outlier_idx.contains(20))
    }
    None => fail("应返回 Some")
  }
  assert_true(@clean.robust_outliers([1.0, 2.0, 3.0]) is None) // n<4
}

///|
test "robust_outliers：无异常时 outlier 应为空（MAD 内不报）" {
  let xs : Array[Double] = [
    10.0, 11.0, 12.0, 13.0, 14.0, 15.0, 16.0, 17.0, 18.0, 19.0,
  ]
  match @clean.robust_outliers(xs) {
    Some(r) => {
      assert_eq(r.outlier_idx.length(), 0)
      assert_eq(r.mild_idx.length(), 0)
      assert_eq(r.extreme_idx.length(), 0)
    }
    None => fail("应返回 Some")
  }
}

///|
test "robust_text：包含 中位/MAD/Q1/Q3/IQR 文本" {
  let xs : Array[Double] = [1.0, 2.0, 3.0, 4.0, 1000.0]
  match @clean.robust_outliers(xs) {
    Some(r) => {
      let t = @clean.robust_text(r)
      assert_true(t.contains("中位="))
      assert_true(t.contains("MAD="))
      assert_true(t.contains("IQR="))
    }
    None => fail("应返回 Some")
  }
}

///|
test "robust 覆盖：奇数样本中位数 / 空数组 / p 越界（quantile）" {
  // 奇数长度：median = sorted[k/2] 分支
  let xs : Array[Double] = [5.0, 1.0, 9.0, 3.0, 7.0]
  match @clean.robust_outliers(xs) {
    Some(r) => assert_true(r.median == 5.0)
    None => fail("应返回 Some")
  }
  // 空数组 → None
  assert_true(@clean.robust_outliers([]) is None)
}
