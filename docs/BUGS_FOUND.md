# 验证过程发现的真实问题（BUGS FOUND）

> 这一页是「开发与验证能力」维度的直接证据：**验证不是形式，确实抓出了 bug**。
> 分三类：真实功能缺陷（交给实现方修）、验证工具自身缺陷（对拍脚本）、数据/文档过期。

## A. 真实功能缺陷（实现侧，已修 + 有回归测试）

| # | 问题 | 怎么发现 | 症状 | 修复 | 回归测试 |
|---|---|---|---|---|---|
| 1 | **危急值规则不认国标用词「血清X」** | 用真实病例（`examples/case_demo.txt`，62 岁男）跑 `--ref` | 规则只匹配 `血钾`，而 WS/T 404 的正式名称是「血清钾」→ `血清钾 6.3` 判「高」但**不进危急值**（应 >6.0 命中） | 给血钾/血钠/血钙/血氨补别名：`血清钾/血清钠/血清钙/血清氨`、`钾离子/钠离子` | `critical_test.mbt`「血清X 写法也能命中」「钾离子/钠离子」 |
| 2 | **CLI 的 JSON 是手工拼接** | 检查 `main.mbt` 的 JSON 输出路径 | 把 `derived` 字段拼在 `report_to_json` 的字符串上（截尾 `}` 再拼）——`note`/`label` 含 `"` 或 `\` 时会产出**非法 JSON** | 库层 `derived_to_json` + `report_to_json_with_derived`，CLI 改用库函数 | `derived_test.mbt`「含引号/特殊字符也能被正确转义」、`report_test.mbt`「report_to_json_with_derived」 |
| 3 | **全角等号 `＝` 未被归一化** | 补 range 分支测试时试了 `＜＝5.0` | `＜＝5.0` 解析失败（只处理了 `<` `>`，没有 `＝`） | `normalize_range_text` 加 `'＝' => "="` | `range_test.mbt`「全角符号归一化」 |
| 4 | **危急值规则与「总钙」的误匹配风险** | 加「离子钙（游离钙）」规则时的互斥检查 | 若「游离钙」同时命中总钙规则（或 `血钙 2.2` 命中离子钙）会误报 | 离子钙规则只认 `游离钙/离子钙/ICA`；总钙规则排除 `离子/游离` | `critical_test.mbt`「离子钙危急值」里断言 `血钙 2.2` 不命中 |
| 5 | **`moon bench` 找不到基准** | 首次 `moon bench` 报 `no test entry found` | 用了 `@bench.Bench` + 普通 `test` 块；`moon bench` 只认 `test "..." (b : @bench.T)` | 重写为 `@bench.T` 块 | `bench_test.mbt`（`moon bench` 可跑） |
| 6 | **`moon test --deny-warn` 下 `@bench` 未使用警告** | 把 bench 直接放进主 import | CI 的 `--deny-warn` 把「unused package bench」当错误 | `moon.pkg` 用 `for "test"` 的 test-only import | CI 三系统通过 |

## B. 验证工具自身的缺陷（对拍脚本，已修）

| # | 问题 | 怎么发现 | 修复 |
|---|---|---|---|
| 7 | Python 参考实现不解析**负数区间**（`-1.3-1.5` 按 2/3/4 段拆分） | `cross_check.py 120` 出现 24 组 level 差异 | 按 2/3/4 段规则重写 `ref_judge` |
| 8 | Python 单位归一化漏 `×→x`、`⁹→^9` | 白细胞 `×10^9/L` 危急值 1 组差异 | 补齐归一化（与 MoonBit 同规则） |

> 这两条不是 MoonBit 的错——但说明「对拍」的价值：**两边都必须接受同一规格的检验**，差异会逼出规格细节。
> 修完后 300 / 500 / 1000 组全部 0 差异。

## C. 数据/文档过期（材料一致性，已修）

| # | 问题 | 修复 |
|---|---|---|
| 9 | `docs/ACCEPTANCE.md` 残留 5,157 行 / 137 测试 / 覆盖率 920/957 | 改为 5,400 行 / 152 测试 / 977/1016 = 96.2% |
| 10 | 申报书「25 条规则」清单只列了 21 个 | 补 离子钙 / 碳酸氢盐 / 血氯 / 血镁 |
| 11 | 多份 md 的「21 条」「96.1%」「137 个」 | 批量清查为 25 条 / 96.2% / 152 个 |

## 证据链（可复现）

```bash
moon test --deny-warn --target all        # 152/152，4 后端
python scripts/cross_check.py 1000        # 1000 组，0 差异
moon coverage analyze && moon coverage report -f summary -p CAlM123451/labguard/labguard
# → Total: 977/1016 = 96.2%
moon bench --target native -p CAlM123451/labguard/labguard   # 6 条路径
```

## 结论

- **6 个真实功能缺陷**（#1–#6）都被回归测试锁住，不会复发；
- 对拍脚本自身 2 个 bug 说明这套「独立实现对拍」是**真的独立**（不是抄实现）；
- 文档过期证明「数字要跟着代码走」——CI 里的接口基线（`moon info` diff）就是防止这种漂移。
