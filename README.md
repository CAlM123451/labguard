# labguard

**医学检验参考值与危急值判定库（MoonBit 库 + CLI）**

输入 `名称 | 数值 | 单位 | 参考范围`，输出低/正常/高判定、危急值与需核实项。项目强调可追溯规则、明确单位边界和「不确定就不猜」的安全语义，仅用于教学与检验结果整理，不构成医疗建议。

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
