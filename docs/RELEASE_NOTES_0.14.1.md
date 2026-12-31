# labguard v0.14.1 发布说明

> 2026-12-31 ｜ `moon add CAlM123451/labguard@0.14.1` ｜ 上一版：[v0.14.0](https://github.com/CAlM123451/labguard/blob/main/docs/RELEASE_NOTES_0.14.0.md)

## 这是一次什么发版

**纯文档口径修正。** 0.14.0 于 21:47 发布后，我们在仓库里发现 4 个文档文件仍带着过期数字或错误的版本归属，本次补齐。

**库 API 零变化，代码与 0.14.0 完全相同** —— `moon add CAlM123451/labguard@0.14.1` 与 0.14.0 用法一致，升级不需要改任何调用代码。

## 修了什么

| 文件 | 原来 | 现在 |
|---|---|---|
| `CITATION.cff` | abstract 写「识别 **40** 条危急值规则」「三包 **323** 测试」 | **42** 条规则 / **450** 测试（覆盖率 3460/3460、对拍 10000 组） |
| `docs/RULE_REFS.md` | 「在 **0.13.0** 用更精确的检索词重新检索」 | 「在 **0.14.0** …」——文献补齐实际发生在 0.13.0 之后 |
| `docs/ICD11_MAP.md` | 「**0.13.0** 新增的 12 条里…」 | 「**0.14.0** 起新增的 12 条里…」 |
| `docs/ACCEPTANCE.md` | 「（**0.13.0** 新增 12 条中 9 条补到码）」 | 「（**0.14.0** 起新增 12 条中 9 条补到码）」 |

版本号引用同步到 0.14.1：`moon.mod` / `CITATION.cff` / CLI `--version` / README 徽章与引用 / demo 页脚 / `ACCEPTANCE` / `POST_TEMPLATES`。
文档数 78 → **79**（新增本文件）。

> 为什么要单独发一版：mooncakes 的 0.14.0 包是 21:47 打包的，不含这 4 个文档修正。
> 发 0.14.1 是为了让「仓库快照」与「mooncakes 已发布包」保持一致，而不是去改动已发布的 0.14.0。

## 验证结果（与 0.14.0 一致）

- `moon check --deny-warn` / `moon fmt --check` 通过
- 四后端 **450/450**；三包覆盖率 **3460/3460 = 100%**
- CLI 端到端验收 13 项、边界扫描 236 点 0 mismatch、单位/全角/BUN 扫描 31/31
- 对拍 **10000 组 0 差异**；JS fuzz **155,040 次 0 失败**
- CI 三系统（ubuntu / macOS / windows）success

## 升级

```bash
moon add CAlM123451/labguard@0.14.1
```

无 API 变化，从 0.13.0 / 0.14.0 升级都不需要改调用代码。

## 链接

- v0.14.0 发布说明：https://github.com/CAlM123451/labguard/blob/main/docs/RELEASE_NOTES_0.14.0.md
- 验收自查（官方 9 条对照表）：https://github.com/CAlM123451/labguard/blob/main/docs/ACCEPTANCE.md
- 16 条可复现证据：https://github.com/CAlM123451/labguard/blob/main/docs/EVIDENCE.md
- 在线 demo：https://calm123451.github.io/labguard/demo/
- mooncakes：https://mooncakes.io/docs/CAlM123451/labguard

许可证：Apache-2.0。不构成医疗建议，仅用于教学与检验结果整理。
