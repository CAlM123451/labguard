name = "CAlM123451/labguard"

version = "0.12.0"

readme = "README.mbt.md"

repository = "https://github.com/CAlM123451/labguard"

license = "Apache-2.0"

keywords = [
  "clinical",
  "laboratory",
  "reference-range",
  "critical-value",
  "egfr",
  "ws-t-404",
]

preferred_target = "wasm-gc"

description = "医学检验参考值与危急值判定库：参考范围解析与判定、40 条危急值规则、WS/T 404/780 参考区间表（34 分析物 70 条 + LOINC）、eGFR/校正钙/AG/渗透压/A-a/HCO3/SBE 、RCV 连续结果判断与 CPS 危急值临近评分、个体化参考区间 PRI、趋势评分 TrendScore、分布拟合 DistributionFit、多指标联合评分 MAS 等临床计算。另有通用概率/统计模拟（mc）与数据清洗/校验（clean）两个子包；LMS/HD 分位/CDL/多变量参考区域/多重检验/阈值评价/个体性指数/六西格玛等 15 块方法学。"

import {
  "moonbitlang/x@0.5.10",
}
