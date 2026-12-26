// 稳健异常值检测（robust outlier detection）—— 清洗包的「第二阶段」。
//
// 背景：clean/csv.mbt 的 column_stats 用的是「|z|>3」（均值±SD）——但它对**异常值敏感**
//   （一个极端值会把均值/SD 拉歪 → 掩盖其他异常）。
// 稳健方法（不依赖均值/SD）：
//   - MAD-based z：modified z = 0.6745·(x−median)/MAD，|z|>3.5 → 异常（Iglewicz & Hoaglin）
//   - Tukey fences：Q1−1.5·IQR / Q3+1.5·IQR → 「轻度离群」；3·IQR → 「极端离群」。

///|
/// 分位数（线性插值，sorted 升序）。p∈[0,1]；空/非法 → None。
fn quantile_sorted(sorted : Array[Double], p : Double) -> Double {
  // 内部调用 p=0.25/0.75（∈(0,1)），n>=4 → pos∈[0.75, 2.25] → lo+1<n 恒成立，无需钳位
  let n = sorted.length()
  let pos = p * (n - 1).to_double()
  let lo = pos.to_int()
  let frac = pos - lo.to_double()
  sorted[lo] * (1.0 - frac) + sorted[lo + 1] * frac
}

///|
/// 中位数（sorted 升序）。
fn median_sorted(sorted : Array[Double]) -> Double {
  // 调用方保证非空（robust_outliers 已要求 n>=4；mad_sorted 的 dev 非空）
  let n = sorted.length()
  if n % 2 == 1 {
    sorted[n / 2]
  } else {
    (sorted[n / 2 - 1] + sorted[n / 2]) / 2.0
  }
}

///|
/// 中位绝对偏差 MAD：median(|x_i − median|)。
fn mad_sorted(sorted : Array[Double]) -> Double {
  let m = median_sorted(sorted)
  let dev : Array[Double] = []
  for x in sorted {
    let d = x - m
    dev.push(if d < 0.0 { -d } else { d })
  }
  dev.sort()
  median_sorted(dev)
}

///|
/// 稳健异常值判定结果。
#derive(Debug, Eq)
pub struct RobustOutliers {
  median : Double
  mad : Double
  q1 : Double
  q3 : Double
  iqr : Double
  outlier_idx : Array[Int32] // 原数组下标（|modified z| > 3.5）
  extreme_idx : Array[Int32] // Tukey 极端离群（<Q1−3IQR 或 >Q3+3IQR）
  mild_idx : Array[Int32] // Tukey 轻度离群（1.5IQR 外）
}

///|
/// 稳健异常值检测：MAD 修正 z + Tukey 栅栏。
/// xs 原始顺序（未排序）；n<4 → None（样本太小不可靠）。
pub fn robust_outliers(xs : Array[Double]) -> RobustOutliers? {
  let n = xs.length()
  if n < 4 {
    return None
  }
  let sorted = xs.copy()
  sorted.sort()
  let med = median_sorted(sorted)
  let mad = mad_sorted(sorted)
  let q1 = quantile_sorted(sorted, 0.25)
  let q3 = quantile_sorted(sorted, 0.75)
  let iqr = q3 - q1
  let outlier_idx : Array[Int32] = []
  let mild_idx : Array[Int32] = []
  let extreme_idx : Array[Int32] = []
  for i, x in xs {
    // modified z ≥ 3.5 → 异常（MAD=0 时跳过，避免除零）
    if mad > 0.0 {
      let z = 0.6745 * (x - med) / mad
      let az = if z < 0.0 { -z } else { z }
      if az > 3.5 {
        outlier_idx.push(i)
      }
    }
    // Tukey：1.5 IQR 外 → 轻度；3 IQR 外 → 极端
    if x < q1 - 1.5 * iqr || x > q3 + 1.5 * iqr {
      mild_idx.push(i)
    }
    if x < q1 - 3.0 * iqr || x > q3 + 3.0 * iqr {
      extreme_idx.push(i)
    }
  }
  Some({ median: med, mad, q1, q3, iqr, outlier_idx, extreme_idx, mild_idx, })
}

///|
/// 稳健异常值报告的文本。
pub fn robust_text(r : RobustOutliers) -> String {
  "中位=" +
  r.median.to_string() +
  " MAD=" +
  r.mad.to_string() +
  " Q1=" +
  r.q1.to_string() +
  " Q3=" +
  r.q3.to_string() +
  " IQR=" +
  r.iqr.to_string() +
  "；MAD-z>3.5 判异常 " +
  r.outlier_idx.length().to_string() +
  " 个；Tukey 轻度 " +
  r.mild_idx.length().to_string() +
  " 个 / 极端 " +
  r.extreme_idx.length().to_string() +
  " 个"
}
