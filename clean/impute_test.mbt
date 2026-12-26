// 缺失值插补测试。

///|
test "impute_median / impute_mean：缺失用中位/均值填" {
  // 用 NaN 表示缺失（另一个 NaN 常量）
  let nan = 0.0 / 0.0
  let with_missing : Array[Double] = [1.0, 2.0, nan, 4.0, 5.0]
  match @clean.impute_median(with_missing) {
    Some(out) => {
      assert_eq(out.length(), 5)
      // 观测值 [1,2,4,5] 中位 3（sorted 中位取 [2]）→ 缺失填 3
      assert_true(out[2] == 3.0)
    }
    None => fail("应返回 Some")
  }
  match @clean.impute_mean(with_missing) {
    Some(out) => assert_true(out[2] > 2.99 && out[2] < 3.01) // (1+2+4+5)/4 = 3
    None => fail("应返回 Some")
  }
  // 全缺失 → None
  let all_nan : Array[Double] = [nan, nan]
  assert_true(@clean.impute_median(all_nan) is None)
  assert_true(@clean.impute_mean(all_nan) is None)
  assert_true(@clean.impute_mean([]) is None)
}

///|
test "impute_linear：中间线性插值 + 两端前向/后向填充" {
  let nan = 0.0 / 0.0
  let xs : Array[Double] = [nan, 2.0, nan, 6.0, nan]
  match @clean.impute_linear(xs) {
    Some(out) => {
      assert_true(out[0] == 2.0) // 前向填充
      assert_true(out[2] > 3.9 && out[2] < 4.1) // (2+6)/2 = 4
      assert_true(out[4] == 6.0) // 后向填充
    }
    None => fail("应返回 Some")
  }
  assert_true(@clean.impute_linear([nan, nan]) is None)
  assert_true(@clean.impute_linear([]) is None)
}

///|
test "multiple_impute：M 次插补 → Rubin 合并（mean/total_sd）" {
  let nan = 0.0 / 0.0
  let xs : Array[Double] = [1.0, 2.0, nan, 4.0, 5.0, nan, 7.0]
  match @clean.multiple_impute(xs, 20, 42L) {
    Some((means, res)) => {
      assert_eq(means.length(), 20)
      assert_eq(res.m, 20)
      assert_true(res.mean > 0.0)
      assert_true(res.total_sd > 0.0)
      assert_true(res.within_var > 0.0)
    }
    None => fail("应返回 Some")
  }
  // 参数非法
  assert_true(@clean.multiple_impute(xs, 1, 42L) is None)
  assert_true(@clean.multiple_impute([nan], 5, 42L) is None)
}

///|
test "impute_median 奇数样本：中位取 sorted[k/2]" {
  let nan = 0.0 / 0.0
  let xs : Array[Double] = [1.0, 5.0, nan, 3.0, 9.0]
  match @clean.impute_median(xs) {
    Some(out) =>
      // 观测 [1,3,5,9]（4 个）→ 中位 (3+5)/2=4；这里为了覆盖奇数分支，用 5 个观测 + 1 缺失
      assert_true(out[2] == 4.0)
    None => fail("应返回 Some")
  }
  // 5 个观测 + 1 缺失 → 奇数（k=5）→ sorted[2]
  let xs2 : Array[Double] = [1.0, 2.0, nan, 3.0, 4.0, 5.0]
  match @clean.impute_median(xs2) {
    Some(out2) => assert_true(out2[2] == 3.0) // 观测 [1,2,3,4,5] 中位 3
    None => fail("应返回 Some")
  }
}
