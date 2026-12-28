#!/usr/bin/env node
// 端到端桥接：把「文本 → 判定 JSON」从 MoonBit 编译的 JS 里跑出来（不是 Python 重写）。
// 用法：node scripts/run_demo_bridge.mjs <输入txt> <输出json>
//   输入格式：每行 `名称 | 值 | 单位 | 参考范围`
// 目的：让 Python 端到端实验可以调用「真正发布给浏览器的那个模块」，而不是重新实现一遍规则。
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

const MOD = process.env.LABGUARD_JS_MOD
  ? pathToFileURL(path.resolve(process.env.LABGUARD_JS_MOD)).href
  : pathToFileURL(path.resolve('demo/site/labguard_demo.js')).href;
const { labguard_demo } = await import(MOD);

const inPath = process.argv[2];
const outPath = process.argv[3];
const lines = fs.readFileSync(inPath, 'utf8').split(/\r?\n/).filter(s => s.trim().length > 0);
// 逐行调用：保留「一条输入 → 一条结果」的对齐关系（避免空行合并导致错位）
const out = lines.map(l => {
  const r = JSON.parse(labguard_demo(l));
  return { line: l, items: r.items.map(it => ({ name: it.name, value: it.value, unit: it.unit, level: it.level, arrow: it.arrow })), criticals: r.criticals.map(c => ({ label: c.label, name: c.name, value: c.value })), verifies: r.verifies.length, proximities: r.proximities.length };
});
fs.writeFileSync(outPath, JSON.stringify(out));
console.log(JSON.stringify({ lines: lines.length, out: out.length }));
