// 阈值评价：Youden 指数（选最优截断）+ 决策曲线分析 DCA（这个阈值有没有临床价值）。
//
// 文献：Vickers AJ, Elkin EB (2006) Med Decis Making, PMID 17099194（DCA）；
//       Youden WJ (1950) Cancer 3:32-35（Youden index）；PMID 30359546 / 33074064。
//
// 背景：CDL 阈值（如血糖 7.0）从哪来？——除了「指南」，还可以用「数据」找：
//   Youden J = 灵敏度 + 特异度 − 1：在候选阈值上最大 → 「最佳截断」；
//   DCA 净获益 NB = TP/n − FP/n · pt/(1−pt)：给定「患者/医生愿意为 1 个真阳性接受多少假阳性」pt，
//      阈值有没有「净获益」？NB>0 才值得用。

///|
/// Youden 评价结果。
#derive(Debug, Eq)
pub struct YoudenPoint {
  threshold : Double
  sensitivity : Double // 灵敏度（%）
  specificity : Double // 特异度（%）
  youden : Double // J = sens + spec − 1（0~1）
}

///|
/// 在候选阈值上算 Youden 指数（higher=阳性；case = 有病）。
/// thresholds 为空 / 样本为空 → None。
pub fn youden_scan(
  cases : Array[Double],
  controls : Array[Double],
  thresholds : Array[Double],
) -> Array[YoudenPoint]? {
  let nc = cases.length()
  let nk = controls.length()
  if nc == 0 || nk == 0 || thresholds.length() == 0 {
    return None
  }
  let out : Array[YoudenPoint] = []
  for t in thresholds {
    let mut tp = 0
    for v in cases {
      if v >= t {
        tp = tp + 1
      }
    }
    let mut tn = 0
    for v in controls {
      if v < t {
        tn = tn + 1
      }
    }
    let sens = tp.to_double() / nc.to_double()
    let spec = tn.to_double() / nk.to_double()
    out.push({
      threshold: t,
      sensitivity: sens * 100.0,
      specificity: spec * 100.0,
      youden: sens + spec - 1.0,
    })
  }
  Some(out)
}

///|
/// 取 Youden 最大的那一点（并列取第一个）。
pub fn best_youden(points : Array[YoudenPoint]) -> YoudenPoint? {
  if points.length() == 0 {
    return None
  }
  let mut best = points[0]
  for p in points {
    if p.youden > best.youden {
      best = p
    }
  }
  Some(best)
}

///|
/// DCA 净获益：NB = TP/n − (FP/n)·(pt/(1−pt))。
/// 输入：cases/controls 的预测值（>= threshold 判阳性）、阈值 t、pt（患者阈值概率 0<pt<1）。
/// 非法（pt<=0 或 pt>=1）→ None。
pub fn net_benefit(
  cases : Array[Double],
  controls : Array[Double],
  t : Double,
  pt : Double,
) -> Double? {
  let n = cases.length() + controls.length()
  if n == 0 || !pt.is_finite() || pt <= 0.0 || pt >= 1.0 {
    return None
  }
  let mut tp = 0
  for v in cases {
    if v >= t {
      tp = tp + 1
    }
  }
  let mut fp = 0
  for v in controls {
    if v >= t {
      fp = fp + 1
    }
  }
  let w = pt / (1.0 - pt)
  Some(tp.to_double() / n.to_double() - fp.to_double() / n.to_double() * w)
}

///|
/// 「全治」策略的净获益：NB_all = (prevalence) − (1−prevalence)·pt/(1−pt)。
/// prevalence = cases/(cases+controls)。
pub fn net_benefit_all(
  cases_n : Int32,
  controls_n : Int32,
  pt : Double,
) -> Double? {
  let n = cases_n + controls_n
  if n == 0 || !pt.is_finite() || pt <= 0.0 || pt >= 1.0 {
    return None
  }
  let prev = cases_n.to_double() / n.to_double()
  Some(prev - (1.0 - prev) * pt / (1.0 - pt))
}
