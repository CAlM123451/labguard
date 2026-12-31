# labguard v0.13.0 发布说明

> 2026-12-31 ｜ `moon add CAlM123451/labguard@0.13.0` ｜ 上一版：[v0.12.0](https://github.com/CAlM123451/labguard/blob/main/docs/RELEASE_NOTES_0.12.0.md)

## 核心变化

### 医疗与单位正确性

- 修正血小板、白细胞、ANC 裸 `/L` 的量纲换算（÷10⁹），避免危急值漏报或方向反转。
- 派生计算统一按公式单位换算并保留 BUN 口径；`--ref` 不再把异量纲结果直接与国标区间比较。
- `audit` 与 `check --audit` 共用 `normalize_interval_value`，支持等价单位换算并保留原始展示；补充 analyte 与规则 ID 映射。
- `analyte_key` 复用统一 `name_key`，修复多单词名称空白归一化，支持 `Blood Urea Nitrogen`。

### 数值与统计

- 修正参考限二项秩 CI 的覆盖事件为 `r_low ≤ K ≤ r_high−1`，无法达到目标覆盖时返回 `None`。
- Jarque–Bera 偏度、峰度改用总体中心矩；样本 SD 仅用于展示。
- 严格拒绝千分位多点、空小数和尾随垃圾；CPS 中间溢出不再进入 JSON。

### CLI 与工程验证

- `check` 格式选项支持任意顺序；用法、参数和读文件错误统一退出 1，危急值退出 2。
- 新增 `scripts/cli_acceptance.py` 13 项端到端验收，覆盖错误码、正常输出、JSON 顺序和 audit 单位。
- bench 在命令失败、基准缺失或重复时失败关闭；CI 修复不可达的 CPS/PRI 步骤，增加 PR 触发、单位扫描和 CLI 验收。
- pre-commit 对齐格式、零警告静态检查和 native 测试；Python 扫描脚本兼容 Windows UTF-8 控制台。

## 验证结果

- `moon check --deny-warn`、`moon fmt --check` 通过。
- 四后端 debug 与 release 均为 **450/450**。
- labguard / mc / clean 覆盖率合计 **3460/3460 = 100%**。
- CLI 验收 **13/13**；边界扫描 **236 点 0 mismatch**；单位扫描 **31/31**。
- Python 对拍 **200 组 0 差异**；CLI↔JS **300 行 / 715 条一致**；JS 模糊调用 **33,040 次 0 失败**。
- RCV、CPS、PRI 模拟通过；6 条性能基准均在阈值内。
- `moon publish` 通过（解压包 `moon check` 也通过），已发布到 mooncakes `0.13.0`。

## 发布状态

已发布：mooncakes `0.13.0` + GitHub Release `v0.13.0`；CI 三系统 success；README 徽章/引用版本/说明已同步。
