// clean 包测试：CSV 解析（引号/换行/BOM）+ 缺失/异常统计。

///|
test "parse_csv：基本 3 列 + 引号内逗号 + 双引号转义" {
  let t = @clean.parse_csv(
    "name,age,note\n张三,30,\"a,b\"\n李四,25,\"say \"\"hi\"\"\"\n",
  )
  assert_eq(t.header.length(), 3)
  assert_eq(t.rows.length(), 2)
  assert_eq(t.rows[0][0], "张三")
  assert_eq(t.rows[0][2], "a,b")
  assert_eq(t.rows[1][2], "say \"hi\"")
}

///|
test "parse_csv：BOM 剥离 + 空表 + 引号内换行" {
  let t = @clean.parse_csv("\u{FEFF}a,b\n1,2\n")
  assert_eq(t.header[0], "a")
  assert_eq(t.rows.length(), 1)
  // 引号内换行
  let t2 = @clean.parse_csv("a,b\n1,\"x\ny\"\n")
  assert_eq(t2.rows.length(), 1)
  assert_true(t2.rows[0][1].contains("\n"))
  // 空文本
  let t3 = @clean.parse_csv("")
  assert_eq(t3.header.length(), 0)
  assert_eq(t3.rows.length(), 0)
}

///|
test "is_missing：空/?/NA/N/A/null/nan/none（大小写）" {
  assert_true(@clean.is_missing(""))
  assert_true(@clean.is_missing("  "))
  assert_true(@clean.is_missing("?"))
  assert_true(@clean.is_missing("NA"))
  assert_true(@clean.is_missing("nan"))
  assert_true(@clean.is_missing("N/A"))
  assert_false(@clean.is_missing("0"))
  assert_false(@clean.is_missing("normal"))
}

///|
test "column_stats：缺失计数 + 均值/SD + 离群" {
  // 10 个值 1..10，加 1 个缺失 + 1 个离群 100
  let t = @clean.parse_csv("v\n1\n2\n3\n4\n5\n6\n7\n8\n9\n10\n?\n1000\n")
  match @clean.column_stats(t, 0) {
    Some(st) => {
      assert_eq(st.n, 12)
      assert_eq(st.missing, 1)
      assert_eq(st.numeric, 11)
      assert_true(st.outliers >= 1) // 1000 的 z≈3.01
      match (st.mean, st.min, st.max) {
        (Some(m), Some(lo), Some(hi)) => {
          assert_true(lo == 1.0 && hi == 1000.0)
          assert_true(m > 0.0)
        }
        _ => fail("应返回 Some")
      }
    }
    None => fail("应返回 Some")
  }
  // 列号越界
  assert_true(@clean.column_stats(t, 5) is None)
  assert_true(@clean.column_stats(t, -1) is None)
}

///|
test "column_stats：全缺失 / 非数值列 → mean=None" {
  let t = @clean.parse_csv("v\n?\n?\n")
  match @clean.column_stats(t, 0) {
    Some(st) => {
      assert_eq(st.missing, 2)
      assert_eq(st.numeric, 0)
      assert_true(st.mean is None)
    }
    None => fail("应返回 Some")
  }
  let t2 = @clean.parse_csv("name\n张三\n李四\n")
  match @clean.column_stats(t2, 0) {
    Some(st) => {
      assert_eq(st.numeric, 0)
      assert_true(st.mean is None)
    }
    None => fail("应返回 Some")
  }
}

///|
test "clean_report：包含行列数 + 每列统计文本" {
  let t = @clean.parse_csv("a,b\n1,x\n2,y\n3,\n")
  let rep = @clean.clean_report(t)
  assert_true(rep.contains("数据清洗报告"))
  assert_true(rep.contains("行=3"))
  assert_true(rep.contains("列=2"))
  assert_true(rep.contains("缺失=1")) // b 列有一个空
  assert_true(rep.contains("均值="))
}

///|
test "覆盖补：无尾部换行 / CR / 非数值列 / fmt3 尾零" {
  // 无尾部换行 → 走「最后一个字段」分支
  let t = @clean.parse_csv("a,b\n1,2")
  assert_eq(t.rows.length(), 1)
  assert_eq(t.rows[0][1], "2")
  // CRLF
  let t2 = @clean.parse_csv("a,b\r\n1,2\r\n")
  assert_eq(t2.rows.length(), 1)
  assert_eq(t2.rows[0][0], "1")
  // 短行（row 长度 < 列数）→ 空串
  let t3 = @clean.parse_csv("a,b,c\n1,2\n")
  match @clean.column_stats(t3, 2) {
    Some(st) => {
      assert_eq(st.n, 1)
      assert_eq(st.missing, 1)
    }
    None => fail("应返回 Some")
  }
  // 非数值列（含非数字）→ to_num None 路径
  let t4 = @clean.parse_csv("v\nabc\ndef\n")
  match @clean.column_stats(t4, 0) {
    Some(st) => {
      assert_eq(st.numeric, 0)
      assert_true(st.mean is None)
    }
    None => fail("应返回 Some")
  }
  // fmt3 走尾零删除：让均值 = 2.0 → "2"（s.contains(".") 且尾零）
  let t5 = @clean.parse_csv("v\n1\n2\n3\n")
  let rep = @clean.clean_report(t5)
  assert_true(rep.contains("均值=2"))
  // 空串数值
  let t6 = @clean.parse_csv("v\n \n1\n")
  assert_true(@clean.column_stats(t6, 0) is Some(_))
  // 负数列（走 lo=v 的分支）
  let t7 = @clean.parse_csv("v\n-5\n-1\n-3\n")
  match @clean.column_stats(t7, 0) {
    Some(st) =>
      match st.min {
        Some(m) => assert_true(m == -5.0)
        None => fail("应有 min")
      }
    None => fail("应返回 Some")
  }
}

///|
test "覆盖补 2：首值非最小 → lo 更新分支" {
  let t = @clean.parse_csv("v\n5\n1\n3\n")
  match @clean.column_stats(t, 0) {
    Some(st) =>
      match st.min {
        Some(m) => assert_true(m == 1.0)
        None => fail("应有 min")
      }
    None => fail("应返回 Some")
  }
}
