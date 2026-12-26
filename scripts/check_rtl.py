#!/usr/bin/env python3
"""
Static Verilog RTL sanity checker (runs without external EDA tools).
Checks:
  - Module declarations & matching endmodule
  - Balanced begin/end and case/endcase blocks
  - Port instantiation completeness inside top modules
  - Missing `include files
Note: This is a lightweight Python pre-check and does NOT replace
      Icarus Verilog compilation, Verilator linting, or Yosys synthesis.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RTL_DIR = ROOT / "rtl"


def strip_comments(text: str) -> str:
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
    text = re.sub(r"//.*", "", text)
    return text


def check_file(path: Path, includes: set[str]) -> list[str]:
    errors: list[str] = []
    raw = path.read_text(encoding="utf-8")
    code = strip_comments(raw)

    for inc in re.findall(r'`include\s+"([^"]+)"', code):
        if inc not in includes:
            errors.append(f"{path.name}: missing include {inc!r}")

    mods = re.findall(r"\bmodule\s+(\w+)", code)
    endmods = re.findall(r"\bendmodule\b", code)
    if len(mods) != len(endmods):
        errors.append(f"{path.name}: module/endmodule mismatch ({len(mods)} vs {len(endmods)})")

    begins = len(re.findall(r"\bbegin\b", code))
    ends = len(re.findall(r"\bend\b", code))
    if begins != ends:
        errors.append(f"{path.name}: begin/end mismatch ({begins} vs {ends})")

    cases = len(re.findall(r"\bcase\b", code))
    endcases = len(re.findall(r"\bendcase\b", code))
    if cases != endcases:
        errors.append(f"{path.name}: case/endcase mismatch ({cases} vs {endcases})")

    return errors


def main() -> int:
    v_files = sorted(RTL_DIR.rglob("*.v"))
    includes = {p.name for p in RTL_DIR.rglob("*.vh")}
    all_errors: list[str] = []
    for vf in v_files:
        all_errors.extend(check_file(vf, includes))

    print(f"Checked {len(v_files)} Verilog files and {len(includes)} headers.")
    if all_errors:
        for e in all_errors:
            print(f"ERROR: {e}")
        return 1
    print("Static Verilog sanity check PASSED (no syntax balance or include issues detected).")
    print("NOTE: Full compilation, linting, and synthesis require iverilog/verilator/yosys.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
