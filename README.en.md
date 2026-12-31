# labguard

**Clinical laboratory reference-interval & critical-value engine — a MoonBit library + CLI**

English summary (full docs are in Chinese: see [README.md](README.md) and [docs/INDEX.md](docs/INDEX.md)).

## What it does

Given lab result lines `name | value | unit | reference range`, labguard:

1. **Parses reference ranges** — `3.5-5.5`, `~`, `—`, `<5.0`, `<=5.0`, `≤5.0`, `>1.0`, `≥1.0`,
   negative ranges (`-1.0-2.0`, `-5--1`), thousands separators (`1,200`), full-width symbols;
2. **Judges low / normal / high** with an auditable note; open/closed bounds are strictly distinguished
   (`<5.0` vs `<=5.0` differ exactly at 5.0);
3. **Detects critical values** — **42 rules**, each with a `source` reference
   (Chongqing consensus 2018, 2023 critical-value quick table, OHSU ionized-calcium values, ...);
   unit conversion (`mg/dL`, `mEq/L`, `kPa`, `/uL`, `×10⁹/L`, ...) with a "converted to ..." note;
   when unsure (unit mismatch / missing upper limit / non-numeric value) it says **"verify"** or
   **"cannot judge"** instead of guessing;
4. **Chinese reference intervals** — WS/T 404 series + WS/T 780-2021: **34 analytes / 70 rows**,
   age × sex stratified, each row carries a standard number and a **LOINC code**
   (34/34 validated via the public LOINC API);
5. **Clinical calculations** — eGFR (CKD-EPI 2021 + KDIGO stage), albumin-corrected calcium,
   anion gap (+ propagation of uncertainty), plasma osmolarity, A-a gradient, P/F ratio,
   HCO₃⁻ from pH/PaCO₂, standard base excess (SBE);
6. **RCV / delta check** — `RCV = √2·Z·√(CVa²+CVi²)`: is the change between two consecutive
   results significant? plus a Bayesian tail probability;
7. **CPS — Critical Proximity Score (original composite model)** — how many "measurement
   fluctuation steps" away from a critical threshold (`RD = |T−v| / (v·√(CVa²+CVi²)/100)`) and
   the k-visit crossing probability (independent retests, `1−(1−Φ̄(RD))^k`); grade A/B/C/D;
8. **WS/T 402 reference-interval verification** — `validate_interval` (20 subjects, ≤2 outside;
   >20, ≤10%).

## Verification

| Item | Result |
|---|---|
| Tests | **450** × 4 backends (wasm / wasm-gc / js / native) |
| Coverage | **100%** (3460/3460, `moon coverage`: labguard 2997 + mc 134 + clean 329) |
| Cross-check | 10,000 random cases vs an independent Python reference: 0 diffs |
| Monte Carlo | 10,000,000 runs on a 4090 server: false-positive rate matches theory (max 0.023 pp) |
| Real public data | NHANES 2011-2018 (26,673 rows) + bootstrap 10,000; 148,061 results screened → 0.088% critical |
| CI | Ubuntu full (incl. boundary scan 59 thresholds / unit scan) + macOS/Windows minimal; weekly literature refresh (cron) |
| Docs | 78 markdown files (index, architecture, clinical sources, CPS, screening, acceptance, ...) |

## Quick start

```bash
git clone https://github.com/CAlM123451/labguard && cd labguard
moon run cmd/main -- check examples/case_demo.txt --ref --age 62 --sex M
```

Or as a library (published on mooncakes.io):

```bash
moon add CAlM123451/labguard
```

```moonbit
let r = @labguard.assess_critical({
  name: "血钾", value: "6.8", unit: "mmol/L", range: "3.5-5.5",
})
match r.hit {
  Some(h) => println(h.rule_id) // "potassium"
  None => println("not critical")
}
```

## CLI

```
labguard check <file> [--json|--md] [--age N] [--sex M|F] [--ref]
labguard rules | rules-src
labguard calc egfr|corrected_calcium|anion_gap|osmolarity|aa_gradient|pf_ratio|hco3|sbe ...
labguard interval <analyte> <age> <M|F>
labguard validate <analyte> <age> <M|F> <v1> <v2> ... | --file samples.csv
labguard delta <analyte> <prev> <cur> [--cva N] [--z N] [--prob]
labguard proximity <value> <threshold> [--cvi N] [--cva N] [--k N]
labguard loinc [<analyte>]
```

Exit codes: `0` no critical value · `2` critical value found · `1` argument/file error.

## Layout

```
labguard/
├── labguard/        # MoonBit library (types, range, judge, units, critical, calc,
│                    #   interval, derived, delta, proximity, report, parse)
├── cmd/main/        # CLI
├── examples/        # sample inputs + expected outputs
├── scripts/         # verification & data scripts (cross-check, Monte Carlo, NHANES, ...)
├── docs/            # 78 documents (Chinese)
└── .github/workflows/  # CI + weekly literature refresh
```

## License

Apache-2.0. Not medical advice; for education / report organization only.
