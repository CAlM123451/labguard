// 判定：把「数值 + 参考范围」判定为 低 / 正常 / 高。

///|
/// 依据参考范围判定一个数值。
/// 区间 `low <= x <= high` 视为正常；上限写法 `x < v`（或 `<=`）超过即偏高；
/// 下限写法 `x > v`（或 `>=`）低于即偏低。
pub fn judge_value(value : Double, range : RangeForm) -> Level {
  match range {
    Between(low, high) =>
      if value < low {
        LowN
      } else if value > high {
        HighN
      } else {
        NormalN
      }
    AtMost(v, inclusive) =>
      if inclusive {
        if value > v {
          HighN
        } else {
          NormalN
        }
      } else if value >= v {
        HighN
      } else {
        NormalN
      }
    AtLeast(v, inclusive) =>
      if inclusive {
        if value < v {
          LowN
        } else {
          NormalN
        }
      } else if value <= v {
        LowN
      } else {
        NormalN
      }
  }
}

///|
/// 判定等级的中文标签：`低` / `正常` / `高`。
pub fn level_text(level : Level) -> String {
  match level {
    LowN => "低"
    NormalN => "正常"
    HighN => "高"
  }
}

///|
/// 判定等级的方向箭头（正常为空串）。
pub fn level_arrow(level : Level) -> String {
  match level {
    LowN => "↓"
    NormalN => ""
    HighN => "↑"
  }
}

///|
/// 判定一条检验结果：解析数值与参考范围，给出等级与人类可读说明。
/// 数值或参考范围无法解析时返回 `None`（调用方应显示「无法判定」而不是猜测）。
pub fn judge_item(item : LabItem) -> Judgement? {
  match (parse_number(item.value), parse_range(item.range)) {
    (Some(v), Some(r)) =>
      match judge_value(v, r) {
        LowN =>
          Some({ level: LowN, note: "低于参考范围 " + range_to_text(r), })
        NormalN =>
          Some({
            level: NormalN,
            note: "在参考范围内 " + range_to_text(r),
          })
        HighN =>
          Some({ level: HighN, note: "高于参考范围 " + range_to_text(r), })
      }
    _ => None
  }
}

///|
/// 一次批量判定的结果行：原始条目 + 判定（可能为 `None`）+ 危急值评估。
#derive(Debug, Eq)
pub(all) struct JudgedItem {
  item : LabItem
  judgement : Judgement?
  critical : CriticalAssessment
}
