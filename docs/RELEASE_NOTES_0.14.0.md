# labguard v0.14.0 发布说明

> 2026-12-31 ｜ `moon add CAlM123451/labguard@0.14.0` ｜ 上一版：[v0.13.0](https://github.com/CAlM123451/labguard/blob/main/docs/RELEASE_NOTES_0.13.0.md)

## 这是一次什么发版

**库 API 零变化。** `labguard` 包本次只改了一行注释（`proximity.mbt` 里「30 条规则」→「42 条规则」），
`mc` / `clean` 两个子包未动；`moon add CAlM123451/labguard@0.14.0` 的用法与 0.13.0 **完全一致**。

改动全部集中在**文档、验证脚本、证据数据与在线 demo**：

| 类别 | 内容 |
|---|---|
| **可复现性** | 20 个 `scripts/*_gpu.py` 加 numpy 回退（`scripts/_gpu_compat.py`）——**没有 4090 / 没装 cupy 的机器也能跑** |
| **证据扩量** | 阈值网格 14 → **22 条规则**（接上 NHANES CBC）；新增**置换检验 p 值**（B=100,000）→ EVIDENCE 第 16 条 |
| **验证规模** | 独立实现对拍 1000 → **10000 组**；JS 接口模糊测试 33,040 → **155,040 次**（0 失败） |
| **文献口径** | 规则 → PubMed 文献补齐到 **42/42**；危急值 → ICD-11 **33/42**（9 条如实留空） |
| **在线 demo** | 深色 → **亮色主题**（五类语义色浅底深字，达 WCAG AA）；「无法判定」行不再留空，改为写明原因 |
| **验收材料** | `docs/ACCEPTANCE.md` 新增「官方 9 条验收标准 → 证据对照表」；`README.md` 首页补核心数字与证据 |

## 新增能力（都不进库包，属离线验证工具）

### 1. GPU 脚本可复现（`scripts/_gpu_compat.py`）

有 cupy 用 GPU，没有自动回退 numpy；脚本开头打印 `backend: cupy|numpy`。
三个环境变量：`LABGUARD_OUT`（输出路径，**防覆盖已发布证据**）、`LABGUARD_B`（重抽样规模）、`LABGUARD_FORCE_NUMPY`（强制 CPU 路径）。

实测对比（4090）：

| 脚本 | 性质 | GPU vs numpy 回退 |
|---|---|---|
| `threshold_grid_gpu` | 纯计数 | **逐位相同（差 0）** |
| `cps_calibrate_gpu` | 含随机数（20 万次） | 8 行最大差 **0.0017**（采样误差量级），结论一致 |

> 诚实边界：`numpy.random` 与 `cupy.random` 随机流不同，**含随机数的脚本不逐位相同，只保证结论一致**。
> 详见 [docs/GPU_USES.md](https://github.com/CAlM123451/labguard/blob/main/docs/GPU_USES.md) 第六节。

### 2. 阈值网格 22 条规则（`scripts/threshold_grid_full.py`）

接上 NHANES **CBC 血常规**文件（`download_nhanes.py` 同步补下载），覆盖 BIOPRO + CBC 两文件。
比较符严格照 `labguard/critical.mbt` 的 `check`（`<` / `<=` / `>` / `>=`）——因此 `总蛋白` / `白蛋白`
与旧表有 1 人量级的差异（旧表一律用严格不等）。旧表 `docs/threshold_grid_gpu.json` **保持不动**，新表是 `docs/threshold_grid_full.json`。

20 条没有 NHANES 公开列的规则**如实列出、不硬凑**（troponin / inr / ph / paco2 / pao2 / lactate / ammonia / amylase /
d_dimer / fibrinogen / aptt / ionized_calcium / bicarbonate / magnesium / procalcitonin / nt_probnp / cholinesterase / myoglobin / ckmb / pt）。

### 3. 置换检验 p 值（`scripts/perm_pvalue_gpu.py`）

NHANES 17 分析物 × 性别两样本置换检验，B=100,000（4090 上 74.6 秒），**17/17 全部 p < 1e-5**。
文档如实写明「**显著 ≠ 有意义**」（n≈25k 时连 0.016 mmol/L 的钙差都显著），
同时指出差异最大的 CK +99.6 / 尿酸 +70.1 / 肌酐 +20.0 与临床已知性别差异一致 → 支持参考区间按性别分列。

## 验证结果

- `moon check --deny-warn`、`moon fmt --check` 通过；
- 四后端 debug 与 release 均为 **450/450**；
- 三包覆盖率 **3460/3460 = 100%**（labguard 2997 + mc 134 + clean 329）；
- 对拍 **10000 组 0 差异**；JS fuzz **155,040 次 0 失败**（最慢 8.16 ms）；
- CLI 端到端验收 13 项、边界扫描 236 点 0 mismatch、单位/全角/BUN 扫描 31/31；
- CI 三系统（ubuntu / macOS / windows）success。

## 升级

```bash
moon add CAlM123451/labguard@0.14.0
```

无 API 变化，从 0.13.0 升级不需要改任何调用代码。

许可证：Apache-2.0。不构成医疗建议，仅用于教学与检验结果整理。
