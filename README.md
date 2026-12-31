# labguard

**医学检验参考值与危急值判定库（MoonBit 库 + CLI）**

输入 `名称 | 数值 | 单位 | 参考范围`，输出低/正常/高判定、危急值与需核实项。项目强调可追溯规则、明确单位边界和「不确定就不猜」的安全语义，仅用于教学与检验结果整理，不构成医疗建议。

## 一眼看懂

| | |
|---|---|
| **是什么** | 参考区间判定 · **42 条危急值规则**（每条带出处）· CPS 危急值临近评分 · RCV 差异 · **34 分析物 / 70 条国标参考区间**（WS/T 404 + 780，带 LOINC）· 15 块方法学 |
| **怎么用** | 库：`moon add CAlM123451/labguard`　CLI：`moon run cmd/main -- check examples/sample.txt` |
| **在线试** | https://calm123451.github.io/labguard/demo/ （纯浏览器本地计算，零网络请求） |
| **凭什么信** | **450 测试 × 4 后端** · 三包覆盖率 **100%**（3460/3460）· 独立实现对拍 **10000 组 0 差异** · JS 模糊测试 **155,040 次 0 失败** · 边界扫描 236 点 0 mismatch · **16 条可复现证据**（[docs/EVIDENCE.md](docs/EVIDENCE.md)） |
| **工程** | **零外部依赖**（`moon.mod` 无 import）· Apache-2.0 · CI 三系统（ubuntu / macOS / windows）· mooncakes `0.14.2` |

> 验收自查与官方 9 条标准逐条对照：[docs/ACCEPTANCE.md](docs/ACCEPTANCE.md)

![labguard 在线 demo](docs/images/demo.png)

## 快速开始

```bash
moon check --deny-warn
moon test --deny-warn --target all
moon run cmd/main -- check examples/case_demo.txt --ref --age 62 --sex M
python scripts/cli_acceptance.py
```

在线体验：https://calm123451.github.io/labguard/demo/

## 文档

- [完整功能、安装与 API 文档](README.mbt.md)
- [评审阅读导航](docs/INDEX.md)
- [架构说明](docs/ARCHITECTURE.md)
- [验证证据](docs/EVIDENCE.md)
- [验收自查](docs/ACCEPTANCE.md)

许可证：[Apache-2.0](LICENSE)
