// 异常共现贝叶斯（Co-occurrence Bayes）—— 新算法：
// 看到某个指标异常时，「还该关注哪些指标」——用 NHANES 26,673 人学出来的条件概率。
//
// 模型：P(B 异常 | A 异常) = P(A∧B) / P(A)；lift = P(B|A) / P(B)。
// 数据：NHANES 2011-2018 × 17 分析物 × WS/T 404 区间（见 docs/COOCCURRENCE.md）。
// 用法：先给一个「已知异常」列表，按 lift 降序返回「还该看」的指标。

///|
/// 一条共现关联：给定 a 异常时，b 异常的条件概率与提升度。
#derive(Debug, Eq)
pub struct CooccurRow {
  a : String // 已知异常
  b : String // 相关异常
  p_b_given_a : Double // P(b 异常 | a 异常) %
  lift : Double // P(b|a)/P(b)；>1 表示正相关
}

///|
/// 内置共现表（从 NHANES 26,673 人学到；P(B|A) 与 lift 见 docs/cooccurrence_bayes.json）。
/// 返回 (a, b, P(B|A)%, lift) 的数组；a 异常时「还该看」的 b 按 lift 排序（只收 lift≥2 的强关联）。
fn cooccur_table() -> Array[(String, String, Double, Double)] {
  [
    // ALT ↔ AST（肝细胞损伤，lift 6.22）
    ("ALT", "AST", 58.81, 6.22),
    ("AST", "ALT", 36.41, 6.22),
    // Na ↔ Cl（水盐，lift 4.86）
    ("血清钠", "血清氯", 30.58, 4.86),
    ("血清氯", "血清钠", 41.26, 4.86),
    // 总蛋白 ↔ 白蛋白（lift 3.22）
    ("总蛋白", "白蛋白", 54.05, 3.22),
    ("白蛋白", "总蛋白", 17.42, 3.22),
    // ALT ↔ GGT、AST ↔ GGT（肝，lift 2.89/2.22）
    ("ALT", "GGT", 38.31, 2.89),
    ("GGT", "ALT", 16.9, 2.89),
    ("AST", "GGT", 29.47, 2.22),
    ("GGT", "AST", 20.99, 2.22),
    // 磷 ↔ ALP（骨/肾，lift 2.72）
    ("磷", "ALP", 41.03, 2.72),
    ("ALP", "磷", 28.36, 2.72),
    // K ↔ Cl（lift 2.25）
    ("血清钾", "血清氯", 14.16, 2.25),
    ("血清氯", "血清钾", 10.26, 2.25),
    // 钙 ↔ 磷（lift 1.99）
    ("总钙", "磷", 20.76, 1.99),
    ("磷", "总钙", 14.44, 1.99),
  ]
}

///|
/// 给定「已知异常」列表 → 返回「还该关注」的指标（按 lift 降序，最多 top_n 条；只收 lift≥min_lift）。
/// 去重：不会返回「已经是已知异常」的 b。
pub fn cooccur_suggest(
  abnormal : Array[String],
  top_n : Int32,
  min_lift : Double,
) -> Array[CooccurRow] {
  let rows : Array[CooccurRow] = []
  for (a, b, p, lift) in cooccur_table() {
    if abnormal.contains(a) && !abnormal.contains(b) && lift >= min_lift {
      rows.push({ a, b, p_b_given_a: p, lift, })
    }
  }
  // 按 lift 降序（插入排序，元素少）
  for i in 1..<rows.length() {
    let cur = rows[i]
    let mut k = i
    while k > 0 && rows[k - 1].lift < cur.lift {
      rows[k] = rows[k - 1]
      k = k - 1
    }
    rows[k] = cur
  }
  let out : Array[CooccurRow] = []
  for i in 0..<rows.length() {
    if i < top_n {
      out.push(rows[i])
    }
  }
  out
}

///|
/// 共现建议的可读文本。
pub fn cooccur_text(
  abnormal : Array[String],
  rows : Array[CooccurRow],
) -> String {
  let sb = StringBuilder()
  sb.write_string(
    "已知异常 " +
    abnormal.length().to_string() +
    " 项 → 建议关注 " +
    rows.length().to_string() +
    " 项：\n",
  )
  for r in rows {
    sb.write_string(
      "  " +
      r.a +
      " 异常 → 建议看 " +
      r.b +
      "（P(" +
      r.b +
      "异常|" +
      r.a +
      "异常)=" +
      format_number(r.p_b_given_a) +
      "%，lift=" +
      format_number(r.lift) +
      "）\n",
    )
  }
  sb.to_string()
}
