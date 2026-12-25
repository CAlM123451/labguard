// 核心数据模型：实验室检验结果、参考范围、判定等级与危急值命中。

///|
/// 参考范围的三种形态。
/// - `Between(low, high)`  闭区间 `low <= x <= high`（如 `3.5-5.5`）
/// - `AtMost(value, inclusive)`  上限 `x < value` 或 `x <= value`（如 `<5.0`、`<=5.0`）
/// - `AtLeast(value, inclusive)` 下限 `x > value` 或 `x >= value`（如 `>1.0`、`>=1.0`）
#derive(Debug, Eq)
pub(all) enum RangeForm {
  Between(Double, Double)
  AtMost(Double, Bool)
  AtLeast(Double, Bool)
}

///|
/// 单项检验结果的判定等级。
#derive(Debug, Eq)
pub(all) enum Level {
  LowN
  NormalN
  HighN
}

///|
/// 一项检验结果（名称、数值文本、单位、参考范围文本）。
/// 数值保留原始文本，判定时再解析，以便在报告中回显原始录入。
#derive(Debug, Eq)
pub(all) struct LabItem {
  name : String
  value : String
  unit : String
  range : String
}

///|
/// 单项判定结果：等级 + 人类可读的判定说明。
#derive(Debug, Eq)
pub(all) struct Judgement {
  level : Level
  note : String
}

///|
/// 危急值命中：规则标识、规则名称、命中原因、原始条目。
#derive(Debug, Eq)
pub(all) struct CriticalHit {
  rule_id : String
  label : String
  reason : String
  source : String
  item : LabItem
}

///|
/// 危急值评估结果：要么命中危急值，要么需要人工核实（单位不匹配 / 缺少参考上限），
/// 要么两者都不是（None）。
#derive(Debug, Eq)
pub(all) struct CriticalAssessment {
  hit : CriticalHit?
  verify : String?
}
