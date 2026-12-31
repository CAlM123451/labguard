#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""bench 回归阈值检查：跑 moon bench，解析 mean，比阈值上限。

阈值取「基线 × 3」（容忍 CI 机器抖动 / 不同 runner 差异），只防「量级回退」。
基线（2026-12-25 本机）：parse_range 2.6ms / judge_value 42µs / assess_critical 3.0ms /
analyze5 3.8ms / lookup_interval 320µs / ckd_epi_2021 215µs（均为 ×1000 或 ×100 的批次耗时）。

用法：python scripts/bench_regression.py
退出码：0 通过；1 有项目超过阈值（量级回退）；2 解析失败/没拿到结果。
"""
import re
import subprocess
import sys

# 名称 → 阈值（单位：毫秒；取 batch 的总耗时 mean）
THRESHOLDS_MS = {
    "parse_range x1000": 8.0,        # 基线 ~2.6ms → 阈值 8ms
    "judge_value x1000": 0.3,         # 基线 ~42µs → 0.3ms
    "assess_critical x1000": 9.0,     # 基线 ~3.0ms
    "analyze 5 items x100": 12.0,     # 基线 ~3.8ms
    "lookup_interval x1000": 1.0,     # 基线 ~320µs
    "ckd_epi_2021 x1000": 1.0,        # 基线 ~215µs
}


def to_ms(num, unit):
    x = float(num)
    u = unit.strip()
    if u == "µs" or u == "us":
        return x / 1000.0
    if u == "ms":
        return x
    if u == "s":
        return x * 1000.0
    if u == "ns":
        return x / 1_000_000.0
    raise ValueError(u)


def main():
    try:
        out = subprocess.run(
            ["moon", "bench", "--target", "native", "-p", "CAlM123451/labguard/labguard"],
            capture_output=True, text=True, encoding="utf-8", errors="ignore", timeout=600,
        )
    except Exception as e:
        print("moon bench 运行失败:", e)
        return 2
    text = out.stdout + "\n" + out.stderr
    if out.returncode != 0:
        print(f"moon bench 运行失败（退出码 {out.returncode}）；原始输出末尾：")
        print(text[-800:])
        return 2
    # 行形如: judge_value x1000       43.25 µs ± 922.32 ns    41.65 µs …
    pat = re.compile(r"^\s*(.+?)\s{2,}([\d.]+)\s*(ns|µs|us|ms|s)\s*±", re.M)
    rows = pat.findall(text)
    if not rows:
        print("没解析到 bench 结果；原始输出末尾：")
        print(text[-800:])
        return 2
    bad = 0
    seen = set()
    print(f"{'基准':<28}{'mean':>12}{'阈值':>10}  判定")
    for name, num, unit in rows:
        name = name.strip()
        if name not in THRESHOLDS_MS:
            continue
        if name in seen:
            print(f"基准重复出现：{name}")
            return 2
        seen.add(name)
        ms = to_ms(num, unit)
        thr = THRESHOLDS_MS[name]
        ok = ms <= thr
        if not ok:
            bad += 1
        print(f"{name:<28}{ms:>9.3f} ms{thr:>8.1f} ms  {'OK' if ok else 'FAIL（量级回退）'}")
    missing = sorted(set(THRESHOLDS_MS) - seen)
    if missing:
        print("\n缺少基准结果（可能改名、删除或未执行）：" + "、".join(missing))
        return 2
    if bad:
        print(f"\n{bad} 项超过阈值 → 可能有性能回退")
        return 1
    print("\n全部在阈值内 → 无性能回退")
    return 0


if __name__ == "__main__":
    sys.exit(main())
