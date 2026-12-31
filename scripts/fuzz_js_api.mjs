#!/usr/bin/env node
// 对外接口模糊测试：直接打 MoonBit 编译出的 JS 模块（demo/site/labguard_demo.js）。
// 目标：① 永不抛异常 / 永不返回非法 JSON  ② 字段类型稳定  ③ 告警数不越界
//       ④ 危急值一定能在 items 里找到对应项  ⑤ 记录最慢一次耗时
// 用法：node scripts/fuzz_js_api.mjs [输出json路径]
// 退出码：0 全部通过；1 有失败。
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

const MOD = process.env.LABGUARD_JS_MOD
  ? pathToFileURL(path.resolve(process.env.LABGUARD_JS_MOD)).href
  : pathToFileURL(path.resolve('demo/site/labguard_demo.js')).href;
const { labguard_demo, labguard_audit, labguard_proximity } = await import(MOD);

let seed = 20261228;
const rnd = () => { seed = (seed * 1103515245 + 12345) & 0x7fffffff; return seed / 0x7fffffff; };
const pick = a => a[Math.floor(rnd() * a.length)];

const NAMES = ['血钾','血钠','血钙','血糖','肌酐','ALT','AST','总胆红素','肌钙蛋白I','C反应蛋白','白蛋白',
  '尿酸','未知项目','','乳酸','乳酸脱氢酶','pH','网织红细胞','白细胞介素'];
const UNITS = ['mmol/L','mg/dL','μmol/L','U/L','ng/mL','g/dL','kU/L','million/uL','','x','%','umol/L'];
const RNGS = ['3.5-5.3','<0.04','≤21','70-99','137-147','','3.5~5.3','-1-5','abc'];
const VAL = ['5.9','6.8','2.5','0','-1','999999','1e9','NaN','待复查','','1.2.3','0.0001','100000000000000000000'];
const FLAGS = ['↑','↓','正常','高','低',''];
const AGES = ['30','0','-1','200','abc','','1e3','30.5'];
const SEX = ['M','F','m','f','男','女','x',''];

const WEIRD = [
  '', ' ', '\n', '\r\n', '|', '|||', '||||', '血钾|', '|5.9|', '血钾 | 5.9',
  '血钾 | 5.9 | mmol/L', '血钾 | 5.9 | mmol/L | 3.5-5.3 | extra',
  '  血钾   |   5.9   |   mmol/L   |   3.5-5.3   ',
  '血钾\t|\t5.9\t|\tmmol/L\t|\t3.5-5.3',
  '💊 | 5.9 | mmol/L | 3.5-5.3',
  'a'.repeat(5000) + ' | 1 | x | 0-1',
  '血钾 | ' + '9'.repeat(400) + ' | mmol/L | 3.5-5.3',
  '血钾 | 6.0 | mmol/L | 3.5-5.3',          // 恰好阈值
  '血钾 | 5.999999 | mmol/L | 3.5-5.3',
  '血钾 | 6.000001 | mmol/L | 3.5-5.3',
];

function checkDemo(out) {
  const r = JSON.parse(out);
  for (const k of ['items','criticals','verifies','proximities']) if (!Array.isArray(r[k])) throw new Error('缺数组 ' + k);
  for (const it of r.items) {
    if (!['high','low','normal','unknown'].includes(it.level)) throw new Error('非法 level ' + it.level);
    if (typeof it.name !== 'string' || typeof it.value !== 'string' || typeof it.unit !== 'string') throw new Error('字段类型不对');
    if (typeof it.note !== 'string') throw new Error('note 非字符串');
  }
  for (const c of r.criticals) {
    if (!r.items.find(it => it.name === c.name && it.value === c.value))
      throw new Error('危急值不在 items 中 ' + c.name + '/' + c.value);
  }
  // 告警计数不得越界：不可能超过条目数
  if (r.criticals.length > r.items.length) throw new Error('criticals 多于 items');
  if (r.verifies.length > r.items.length * 2) throw new Error('verifies 数量异常');
  return r;
}
function checkAudit(out) {
  const r = JSON.parse(out);
  if (r.error) { if (typeof r.error !== 'string') throw new Error('error 非字符串'); return r; }
  for (const k of ['total','consistent','inconsistent','uncovered']) if (typeof r[k] !== 'number') throw new Error('缺 ' + k);
  if (!Array.isArray(r.rows)) throw new Error('rows 非数组');
  if (r.total !== r.rows.length) throw new Error('total != rows.length');
  // 「未判」既非一致也非不一致（设计如此），因此只要求三者之和 <= total
  if (r.consistent + r.inconsistent + r.uncovered > r.total) throw new Error('三项和超过 total');
  return r;
}
function checkProx(out) {
  const r = JSON.parse(out);
  if (r.ok === false) { if (typeof r.error !== 'string') throw new Error('缺 error'); return r; }
  if (r.ok !== true) throw new Error('缺 ok');
  if (!(Number(r.p) >= 0 && Number(r.p) <= 100)) throw new Error('p 越界 ' + r.p);
  if (!(Number(r.steps) >= 0)) throw new Error('steps 越界 ' + r.steps);
  return r;
}

const res = {
  demo: { n: 0, fail: 0, maxMs: 0, totalMs: 0 },
  audit: { n: 0, fail: 0 },
  prox: { n: 0, fail: 0 },
  worst: '',
  levels: { high: 0, low: 0, normal: 0, unknown: 0 },
  counts: { crit: 0, verify: 0, prox: 0 },
};
function attempt(fn, check, bucket) {
  const t = performance.now();
  try {
    const r = check(fn());
    if (bucket === 'demo' && r) {
      for (const it of r.items) res.levels[it.level] = (res.levels[it.level] || 0) + 1;
      res.counts.crit += r.criticals.length;
      res.counts.verify += r.verifies.length;
      res.counts.prox += r.proximities.length;
    }
  } catch (e) { res[bucket].fail++; if (!res.worst) res.worst = bucket + ' :: ' + String(e.message).slice(0, 200); }
  const dt = performance.now() - t;
  if (dt > res.demo.maxMs) res.demo.maxMs = dt;
  res[bucket].n++;
}

const t0 = performance.now();
// ① 2 万组结构化随机输入
for (let i = 0; i < 100000; i++) {
  const lines = [];
  const k = Math.floor(rnd() * 8);
  for (let j = 0; j < k; j++) lines.push([pick(NAMES), pick(VAL), pick(UNITS), pick(RNGS)].join(' | '));
  const txt = lines.join('\n');
  attempt(() => labguard_demo(txt), checkDemo, 'demo');
}
// ② 怪异输入
for (const w of WEIRD) { attempt(() => labguard_demo(w), checkDemo, 'demo'); attempt(() => labguard_demo(w + '\n' + w), checkDemo, 'demo'); }
// ③ 随机字节（含控制字符）—— 曾抓到 escape() 的 bug
for (let i = 0; i < 15000; i++) {
  let s = '';
  const k = Math.floor(rnd() * 60);
  for (let j = 0; j < k; j++) s += String.fromCharCode(Math.floor(rnd() * 200));
  attempt(() => labguard_demo(s), checkDemo, 'demo');
}
// ④ audit / proximity 端口模糊
for (let i = 0; i < 20000; i++) {
  const lines = [];
  const k = Math.floor(rnd() * 6);
  for (let j = 0; j < k; j++) lines.push([pick(NAMES), pick(VAL), pick(UNITS), pick(FLAGS)].join(' | '));
  attempt(() => labguard_audit(lines.join('\n'), pick(AGES), pick(SEX)), checkAudit, 'audit');
}
for (let i = 0; i < 20000; i++) {
  attempt(() => labguard_proximity(
    (rnd() * 40 - 5).toFixed(2), (rnd() * 40).toFixed(2),
    (rnd() * 30).toFixed(1), (rnd() * 10).toFixed(1), String(Math.floor(rnd() * 6))),
    checkProx, 'prox');
}
res.demo.totalMs = +(performance.now() - t0).toFixed(0);
res.demo.maxMs = +res.demo.maxMs.toFixed(2);

const outPath = process.argv[2];
if (outPath) fs.writeFileSync(outPath, JSON.stringify(res, null, 1));
console.log(JSON.stringify(res, null, 1));
const failed = res.demo.fail + res.audit.fail + res.prox.fail;
process.exit(failed > 0 ? 1 : 0);
