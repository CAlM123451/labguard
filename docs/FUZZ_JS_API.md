# 对外接口模糊测试（JS 编译产物）

> 脚本：`node scripts/fuzz_js_api.mjs [输出json]` ｜ 结果：`docs/fuzz_js_api.json`
> 对象：`demo/site/labguard_demo.js`（MoonBit → JS 的最终发布模块，浏览器直接调用）

## 做了什么

| 组 | 输入 | 次数 | 检查 |
|---|---|---|---|
| ① 结构化随机 | 随机 名称/值/单位/参考范围，1–8 行一组 | 100,000 | 合法 JSON、字段类型、level 取值、告警数不越界、危急值必须在 items 里 |
| ② 怪异输入 | 空行 / `|||` / 全角空格 / tab 分隔 / emoji / 5000 字符长行 / 400 位数字 / 恰好等于阈值 / ±1e-6 | 40（20 组 × 单/双行） | 同上 |
| ③ 随机字节 | 随机字符（含控制字符 U+0000–U+00C8） | 15,000 | 同上 |
| ④ audit 端口 | 随机 名称/值/单位/仪器标记 + 非法年龄/性别 | 20,000 | `consistent+inconsistent+uncovered ≤ total`、`total == rows.length` |
| ⑤ proximity 端口 | 随机 值/阈值/CVi/CVa/k | 20,000 | `0 ≤ p ≤ 100`、`steps ≥ 0` |

合计 **155,040** 次调用。

## 结果（修完 bug 后）

| 端口 | 调用次数 | 失败 | 备注 |
|---|---|---|---|
| `labguard_demo` | 115,040 | **0** | 最慢一次 **5~7 ms**（最长那行 5000 字符；随机器负载波动），2.3 万次合计约 1.8~2.0 s |
| `labguard_audit` | 20,000 | **0** | — |
| `labguard_proximity` | 20,000 | **0** | — |

等级分布（100,000 组随机输入共 328,940 条 item）：
`high 87,791` / `low 54,646` / `normal 35,615` / `unknown 150,888`；
告警：危急值 22,547 条、需核实 121,869 条、CPS 临近 822 条。
最慢一次 8.16 ms（100,000 组结构化输入合计 9.7 s）。

## 抓到的 2 个真 bug（都已修）

### 1. JSON 转义漏掉控制字符（RFC 8259）

`escape()` 只处理了 `" \ \n \r \t`，其余控制字符原样输出 → `JSON.parse` 抛
`Bad control character in string literal in JSON at position 21`。

**修**：`demo/demo.mbt` 里 `escape()` 增加 `ch.to_int() < 0x20 → \u00XX`。
**复现**：`node scripts/fuzz_js_api.mjs`（修之前 23,040 次里 867 次失败；现已扩到 155,040 次 0 失败）。

### 2. `\u00XX` 第二位丢失（`hex2` 合并了判等条件）

第一版修法写成
```moonbit
for i, c in digits { if i == hi || i == lo { sb.write_char(c) } }
```
当 `hi == lo`（如 `0x11`、`0xFF`）时只会输出一位 → `\u001` → `Bad Unicode escape`。

**修**：拆成两个独立循环，各查各的。

## 顺带确认的「设计如此」（不是 bug）

- **`audit` 的「未判」不计入一致/不一致**：仪器没给标记时 `verdict="未判"`，
  三项之和可能小于 `total`（`labguard/audit_test.mbt` 已写明这条契约）。
  测试断言因此写成 `三项和 ≤ total`。
- **空参考范围 → `unknown`**：`judge_item` 在 `parse_range` 失败时返回 `None`，
  这是「宁可不判也不猜」的设计，测试里也专门有用例。

## 复现

```bash
# 需要先构建出 demo/site/labguard_demo.js
moon build --target js --release
cp _build/js/release/build/demo/demo.js demo/site/labguard_demo.js
node scripts/fuzz_js_api.mjs docs/fuzz_js_api.json
```

退出码 0 表示全部通过，1 表示有失败（并打印最差一条 `worst`）。
