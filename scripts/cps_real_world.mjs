#!/usr/bin/env node
// 真实人群里的 CPS 临近分布（用浏览器端同一个 JS 模块跑，不是 Python 重写）
// 数据：NHANES 2017-2018 六项生化（n=5896，公共领域，去标识化）
// 用法：node scripts/cps_real_world.mjs [csv] [输出json]
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

const MOD = process.env.LABGUARD_JS_MOD
  ? pathToFileURL(path.resolve(process.env.LABGUARD_JS_MOD)).href
  : pathToFileURL(path.resolve('demo/site/labguard_demo.js')).href;
const { labguard_demo } = await import(MOD);

const csvPath = process.argv[2] || 'examples/nhanes_2017_2018_lab.csv';
const outPath = process.argv[3] || 'docs/cps_real_world.json';

const rows = fs.readFileSync(csvPath, 'utf8').trim().split(/\r?\n/);
const head = rows[0].split(',');
const idx = {}; head.forEach((h, i) => idx[h.trim()] = i);
const num = s => (s === '' || s === undefined) ? NaN : Number(s);

// 每列 → 名称 / 单位 / WS/T 404 参考区间（与 scripts/nhanes_analysis.py 一致）
const MAP = [
  ['potassium', '血清钾', 'mmol/L', '3.5-5.3'],
  ['sodium', '血清钠', 'mmol/L', '137-147'],
  ['creatinine', '肌酐', 'μmol/L', '57-97'],
  ['glucose', '血糖', 'mmol/L', '3.9-6.1'],
  ['calcium', '总钙', 'mmol/L', '2.11-2.52'],
  ['total_bilirubin', '总胆红素', 'μmol/L', '0-21'],
];

const stats = {};
for (const [, name] of MAP) stats[name] = { n: 0, high: 0, low: 0, normal: 0, unknown: 0, crit: 0, prox: 0 };
const sample = { total: 0, withCrit: 0, withProx: 0, withVerify: 0 };
const proxByAmt = {};       // 每人 1 项临近 / 2 项 / ...
const examples = [];

for (let i = 1; i < rows.length; i++) {
  const f = rows[i].split(',');
  if (f.length < 6) continue;
  const lines = [];
  for (const [col, name, unit, rng] of MAP) {
    const v = num(f[idx[col]]);
    if (!Number.isFinite(v) || v <= 0) continue;
    lines.push(`${name} | ${v} | ${unit} | ${rng}`);
  }
  if (!lines.length) continue;
  const r = JSON.parse(labguard_demo(lines.join('\n')));
  sample.total++;
  if (r.criticals.length) sample.withCrit++;
  if (r.verifies.length) sample.withVerify++;
  if (r.proximities.length) {
    sample.withProx++;
    proxByAmt[r.proximities.length] = (proxByAmt[r.proximities.length] || 0) + 1;
  }
  for (const it of r.items) { const s = stats[it.name]; if (s) { s.n++; s[it.level] = (s[it.level] || 0) + 1; } }
  for (const c of r.criticals) { if (stats[c.name]) stats[c.name].crit++; }
  for (const p of r.proximities) {
    const nm = MAP.map(m => m[1]).find(n => p.startsWith(n));
    if (nm && stats[nm]) stats[nm].prox++;
  }
  if (r.proximities.length && examples.length < 8) examples.push({ lines, prox: r.proximities.slice(0, 2) });
}

const out = { source: csvPath, people: sample.total, sample, proxByAmt, stats, examples };
fs.writeFileSync(outPath, JSON.stringify(out, null, 1));
const brief = {
  people: sample.total,
  withCrit: sample.withCrit, withProx: sample.withProx, withVerify: sample.withVerify,
  proxByAmt,
  stats: Object.fromEntries(Object.entries(stats).map(([k, v]) => [k, { n: v.n, high: v.high, low: v.low, normal: v.normal, crit: v.crit, prox: v.prox }])),
};
console.log(JSON.stringify(brief, null, 1));
