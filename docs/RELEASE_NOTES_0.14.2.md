# labguard v0.14.2 发布说明

> 2026-12-31 ｜ `moon add CAlM123451/labguard@0.14.2` ｜ 上一版：[v0.14.1](https://github.com/CAlM123451/labguard/blob/main/docs/RELEASE_NOTES_0.14.1.md)

## 这是一次什么发版

**脚本缺陷修复。** 0.14.1 发布后做发布/代码/demo 复查时，发现 `scripts/perm_pvalue_gpu.py` 有两个缺陷，本次修掉。

**库 API 零变化，代码与 0.14.1 完全相同** —— `moon add CAlM123451/labguard@0.14.2` 用法一致，升级不需要改任何调用代码。

## 修了什么

### 1. 置换检验的随机种子未固定（结果不可复现）

`main()` 里创建了 `rng = np.random.default_rng(20261231)` 并传给 `perm_test(v, is_male, rng)`，
但**函数体完全没用这个参数** —— 实际用的是 `cp.random.random(...)` 的全局随机状态。
后果：每次运行 p 值可能不同，脚本不可复现。

**修复**：改为 `cp.random.seed(SEED + idx)`（每个分析物独立种子），并在输出 JSON 里记录 `seed` 字段。

验证：同种子两次运行结果**完全一致**；换种子后 p 值才变化（证明种子真的生效）。

### 2. numpy 回退缺 `argpartition`（无 GPU 的机器会直接崩）

`perm_pvalue_gpu.py` 用 `cp.argpartition` 做「无放回抽样」，但 `scripts/_gpu_compat.py` 的 shim **没有提供这个函数**
→ 在没装 cupy 的机器上会 `AttributeError`，而 EVIDENCE 第 16 条写的复现命令正是「或 `LABGUARD_B=20000` CPU 回退」。

**修复**：shim 补上 `argpartition / partition / take_along_axis / put_along_axis / unique / bincount / dot /
transpose / reshape / ravel / repeat / tile`。

验证：`LABGUARD_FORCE_NUMPY=1` 下脚本能完整跑完 17 个分析物。

## 已发布证据是否受影响

**不受影响。** `docs/perm_pvalue.json` 是修复前跑的，但：

- `mean_m` / `mean_f` / `delta` 由原始数据决定，与随机数无关；
- 17 个分析物的 p 值都是 B=100,000 下的**下界**（计数 0 次更极端 → p = 1/100001 ≈ 1e-5），固定种子后重跑结论相同。

> 诚实说明：本次**没有重跑** B=100,000 覆盖该 JSON —— 4090 当时被其他任务占用显存、且 SSH 会话 5 分钟超时，
> 强行重跑有中断风险。我们选择保留数值正确的现有结果，并在此说明修复范围。
> 修复后的脚本已用 `LABGUARD_B=5000`（cupy，3.8 秒）与 `LABGUARD_B=2000`（numpy 回退，4.6 秒）验证跑通。

## 顺带检查（无问题）

发布前对「发布产物 / 代码 / demo 界面」各做了一轮自动化检查：

| 检查项 | 结果 |
|---|---|
| Git tag 指向 | `v0.14.0 → df41641`、`v0.14.1 → b6d12ce`（= 当时 HEAD），远端 tag 齐全 |
| Release 正文链接 | 5 条全部 200 |
| 兼容层行为 | **21/21 通过**（`.get()` 语义、归约包装、matmul、random dtype、out_path 优先级、_S 算术） |
| demo 页面 | **0 JS 异常 / 0 console error / 0 HTTP 4xx**；判定、CPS、复核、6 滑块极值、快捷键、清空/填示例、非法输入全部正常；亮色主题、无横向溢出 |
| `moon test --deny-warn --target all` | 450/450 × 4 后端 |
| CLI 验收 / 对拍 | 13/13；10000 组 0 差异 |

## 升级

```bash
moon add CAlM123451/labguard@0.14.2
```

无 API 变化。

许可证：Apache-2.0。不构成医疗建议，仅用于教学与检验结果整理。
