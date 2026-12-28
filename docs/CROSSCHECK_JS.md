# 端到端对拍：命令行 ↔ 浏览器端 JS 模块

> 脚本：`python scripts/cross_check_js.py 1000` ｜ 结果：`docs/cross_check_js.json`
> 桥接：`node scripts/run_demo_bridge.mjs <输入> <输出>`

## 为什么还要对拍一次

原来的 `scripts/cross_check.py` 对拍的是「**Python 独立重写** vs MoonBit CLI」——验证**规则实现对不对**。
这一次对拍的是「**MoonBit CLI（native 目标）** vs **MoonBit 编译出的 JS 模块（在线 demo 真正调用的那个）**」——
验证**两个后端给同一个结论**。

意义：在线 demo 是评审/用户最先点开的东西。如果 demo 和 CLI 结论不一致，等于「你演示的和你说的是两套」。

## 做法

1. 随机生成 1,000 行输入（名称/值/单位/参考范围，12 个名称 × 10 个值 × 7 个单位 × 8 个区间，固定随机种子 20261228）；
2. 一次性喂给 `moon run cmd/main -- check <file> --json`；
3. 同一份文件喂给 `node scripts/run_demo_bridge.mjs`（它 import 的是 `demo/site/labguard_demo.js`）；
4. 逐条比 `(name, value, level, arrow)`，**一条不对就算失败**。

## 结果：1,000 行 / 2,456 条，全一致

```json
{ "n_lines": 1000, "cli_items": 2456, "js_items": 2456, "identical": true, "first_diff": null }
```

## 比的过程中发现的「格式差异」（已归一）

| 项 | CLI (`check --json`) | JS (`labguard_demo`) |
|---|---|---|
| 无法判定的 level | `null` | `"unknown"` |

这不是 bug，是两个接口的序列化风格不同（CLI 用 `null` 表示「没有判定」，JS 用字符串 `"unknown"` 便于前端渲染）。
对拍脚本里做了一层归一：`level in (None, "", "unknown") → "unknown"`，再比较。
**如果以后要统一，建议把 CLI 也改成 `"unknown"`**（记录在这里，暂不改，避免破坏已有消费方）。

## 复现

```bash
moon build --target js --release
cp _build/js/release/build/demo/demo.js demo/site/labguard_demo.js
python scripts/cross_check_js.py 1000
```
