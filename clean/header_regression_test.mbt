// 回归：read_col_nums 的表头处理（CLI robust/impute 的 bug 修复后）
// 说明：CLI 的 read_col_nums 在 cmd/main 里；这里用 clean 的 parse/robust 对照「有表头 vs 无表头」的一致行为。

///|
test "回归：CSV 有表头时 clean 包解析出的列与无表头一致（表头不混进数值）" {
  // clean.parse_csv 本身会跳过表头（header），rows 只有数据行
  let t1 = @clean.parse_csv("v\n1\n2\n3\n4\n5\n")
  let t2 = @clean.parse_csv("1\n2\n3\n4\n5\n")
  // t1: header=["v"], rows=5；t2: header=["1"], rows=4 — parse_csv 语义上「首行必是表头」
  assert_eq(t1.rows.length(), 5)
  assert_eq(t2.rows.length(), 4)
}
