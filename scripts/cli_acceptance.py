#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""CLI 端到端验收：退出码、正常输出、JSON 选项顺序与 audit 单位安全。"""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parent.parent
MOON = shutil.which("moon") or os.path.expandvars(r"%USERPROFILE%\.moon\bin\moon.exe")
# MoonBit native 产物在 Linux 上也叫 main.exe（CI 日志：_build/native/debug/build/cmd/main/main.exe）
_CANDIDATES = ["main.exe", "main"]
EXE = ROOT / "_build" / "native" / "debug" / "build" / "cmd" / "main" / _CANDIDATES[0]
if not EXE.exists():
    _alt = ROOT / "_build" / "native" / "debug" / "build" / "cmd" / "main" / _CANDIDATES[1]
    if _alt.exists():
        EXE = _alt

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    sys.stderr.reconfigure(encoding="utf-8", errors="replace")


def run(args, expected_code):
    out = subprocess.run(
        [str(EXE), *args], cwd=ROOT, capture_output=True,
        text=True, encoding="utf-8", errors="replace", timeout=60,
    )
    if out.returncode != expected_code:
        raise AssertionError(
            f"{args}: exit {out.returncode}, expected {expected_code}\n"
            f"stdout={out.stdout}\nstderr={out.stderr}"
        )
    return out


def main():
    build = subprocess.run(
        [MOON, "build", "--target", "native"], cwd=ROOT,
        capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=600,
    )
    if build.returncode != 0 or not EXE.exists():
        print(build.stdout + build.stderr)
        return 2

    # 参数与读取错误必须失败关闭；正常信息输出不能被误判为错误。
    run(["check"], 1)
    run(["check", "examples/sample.txt", "--jsn"], 1)
    run(["check", "examples/no-such-file.txt"], 1)
    run(["audit", "examples/no-such-file.txt", "30", "M"], 1)
    run(["calc", "egfr", "abc", "40", "M"], 1)
    run(["clean", "examples/no-such-file.csv"], 1)
    run(["refci", "--file", "examples/no-such-file.csv"], 1)
    loinc = run(["loinc", "血钾"], 0)
    assert "2823-3" in loinc.stdout, loinc.stdout
    cooccur = run(["cooccur", "ALT"], 0)
    assert "ALT" in cooccur.stdout, cooccur.stdout

    # --json 在年龄/性别前后必须等价；样例含危急值，因此退出码为 2。
    args_a = ["check", "examples/sample.txt", "--age", "40", "--sex", "M", "--json"]
    args_b = ["check", "examples/sample.txt", "--json", "--age", "40", "--sex", "M"]
    out_a = run(args_a, 2)
    out_b = run(args_b, 2)
    assert out_a.stdout == out_b.stdout, "JSON output depends on option position"
    parsed = json.loads(out_a.stdout)
    assert parsed["summary"]["total"] == 9
    assert parsed["summary"]["critical"] == 4

    # 100 mg/dL 血糖换算后正常；g/dL 不可识别，不能直接与 mmol/L 区间比较。
    content = "血糖 | 100 | mg/dL | 正常\n血糖 | 100 | g/dL | 正常\n"
    fd, temp_name = tempfile.mkstemp(suffix=".txt", text=True)
    try:
        with os.fdopen(fd, "w", encoding="utf-8", newline="") as f:
            f.write(content)
        audit = run(["audit", temp_name, "30", "M"], 0)
        assert "复核 2 条：一致 1，不一致 0，未覆盖 1" in audit.stdout, audit.stdout
        combined = run(["check", temp_name, "--audit", "--age", "30", "--sex", "M"], 0)
        assert "共 2 项：正常 1" in combined.stdout, combined.stdout
        assert "无法判定 1" in combined.stdout, combined.stdout
        assert "复核 2 条：一致 1，不一致 0，未覆盖 1" in combined.stdout, combined.stdout
    finally:
        os.unlink(temp_name)

    print("CLI acceptance: 13 checks passed")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as exc:
        print(f"CLI acceptance failed: {exc}")
        sys.exit(1)
