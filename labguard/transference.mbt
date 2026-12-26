// 参考区间「转应用验证」（transference verification）—— CLSI EP28-A3c 的 20 人验证规则。
//
// 规则（CLSI EP28-A3c）：
//   n=20 的验证样本，统计「落在参考区间外」的人数 e：
//   e <= 2  → 接受（accept）：区间可用
//   3 <= e <= 4 → 再测 20 名（recheck）
//   e > 4   → 拒绝（reject）：需建立本室区间
//   另：n=20 时「e<=2」等价于「≤10% 超出」。
//
// 还提供「接受概率」：若真实「落在区间内」的比例 = 1−p_out，则
//   P(接受) = Σ_{e=0}^{2} C(20,e)·p_out^e·(1−p_out)^(20−e)
// 用于回答「用某个 p_out 的总体来做验证，通过的概率多大」。

///|
/// 转应用验证的判定。
#derive(Debug, Eq)
pub(all) enum TransVerdict {
  Accept // e <= 2
  Recheck // 3 <= e <= 4（再测 20）
  Reject // e > 4
}

///|
/// 把判定转成中文文本。
pub fn trans_text(v : TransVerdict) -> String {
  match v {
    Accept => "接受（区间可用）"
    Recheck => "再测 20 名（再验证）"
    Reject => "拒绝（需建立本室区间）"
  }
}

///|
/// CLSI EP28-A3c 的转应用判定：给定「超出区间的人数 e」与「验证样本量 n」。
/// n=20 时按 e<=2 / 3-4 / >4 判；其他 n 按「≤10%」的同一口径（e/n <= 0.10 接受）。
pub fn transference_verdict(e : Int32, n : Int32) -> TransVerdict? {
  if n <= 0 || e < 0 || e > n {
    return None
  }
  if n == 20 {
    Some(if e <= 2 { Accept } else if e <= 4 { Recheck } else { Reject })
  } else {
    // 通用口径：超出比例 <= 10% → 接受；否则拒绝
    Some(if e.to_double() / n.to_double() <= 0.10 { Accept } else { Reject })
  }
}

///|
/// 给定「超出区间的真实比例 p_out」与 n=20 → 接受概率 P(e<=2)（二项分布）。
/// 用于「这个总体做验证，通过的概率多大」。p_out ∈ [0,1]；非法 → None。
/// 直接求和（n=20 很小，不用 log 空间）。
pub fn accept_probability(p_out : Double, n : Int32) -> Double? {
  if p_out < 0.0 || p_out > 1.0 || n <= 0 {
    return None
  }
  // P(e<=2) = Σ_{e=0}^{2} C(n,e)·p^e·(1−p)^(n−e)
  let mut s = 0.0
  let mut c = 1.0 // C(n,0)
  for e in 0..<=2 {
    if e > 0 {
      c = c * (n - e + 1).to_double() / e.to_double()
    }
    let pe = @math.pow(p_out, e.to_double())
    let q = @math.pow(1.0 - p_out, (n - e).to_double())
    s = s + c * pe * q
  }
  Some(s)
}
