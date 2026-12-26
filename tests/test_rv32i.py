#!/usr/bin/env python3
"""
Automated pytest suite for the RV32I processor project.
Tests:
  - Two-pass assembler correctness (encoding, negative immediates, labels, errors)
  - Golden RV32I ISA simulator edge cases (x0, signed/unsigned, shifts, loads/stores, branches, jal/jalr)
  - All 6 repository programs
  - Static Verilog RTL sanity checker
  - Actual Icarus Verilog testbenches (when iverilog/vvp are available)
"""

from __future__ import annotations

import os
import shutil
import subprocess
import sys
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))

import assembler  # noqa: E402
import rv32i_sim  # noqa: E402


def run_asm_and_sim(src: str, max_steps: int = 200) -> rv32i_sim.RV32ISim:
    words, _, _ = assembler.assemble(src)
    sim = rv32i_sim.RV32ISim(words)
    sim.run(max_steps=max_steps)
    return sim


def find_tool(name: str) -> str | None:
    p = shutil.which(name)
    if p:
        return p
    candidate = Path.home() / "tools" / "oss-cad-suite" / "bin" / f"{name}.exe"
    if candidate.exists():
        return str(candidate)
    return None


def test_x0_immutable() -> None:
    sim = run_asm_and_sim("""
        addi x0, x0, 99
        lui  x0, 0x12345
        jal  x0, next
    next:
        addi x1, x0, 0
        j    halt
    halt:
        j    halt
    """)
    assert sim.regs[0] == 0
    assert sim.regs[1] == 0


def test_negative_immediates_and_shifts() -> None:
    sim = run_asm_and_sim("""
        addi x1, x0, -16
        srai x2, x1, 2
        srli x3, x1, 28
        slli x4, x3, 3
    halt:
        j    halt
    """)
    assert rv32i_sim.s32(sim.regs[1]) == -16
    assert rv32i_sim.s32(sim.regs[2]) == -4
    assert sim.regs[3] == 0xF
    assert sim.regs[4] == 120


def test_signed_vs_unsigned_compare() -> None:
    sim = run_asm_and_sim("""
        addi x1, x0, -1
        addi x2, x0, 1
        slt  x3, x1, x2
        sltu x4, x1, x2
        slti x5, x1, 0
        sltiu x6, x1, 0
    halt:
        j    halt
    """)
    assert sim.regs[3] == 1
    assert sim.regs[4] == 0
    assert sim.regs[5] == 1
    assert sim.regs[6] == 0


def test_byte_half_word_memory() -> None:
    sim = run_asm_and_sim("""
        addi x1, x0, 0x40
        addi x2, x0, -12
        sb   x2, 0(x1)
        lb   x3, 0(x1)
        lbu  x4, 0(x1)
        addi x5, x0, -300
        sh   x5, 4(x1)
        lh   x6, 4(x1)
        lhu  x7, 4(x1)
        lui  x8, 0xABCD1
        addi x8, x8, 0x234
        sw   x8, 8(x1)
        lw   x9, 8(x1)
    halt:
        j    halt
    """)
    assert rv32i_sim.s32(sim.regs[3]) == -12
    assert sim.regs[4] == 244
    assert rv32i_sim.s32(sim.regs[6]) == -300
    assert sim.regs[7] == (0x10000 - 300)
    assert sim.regs[9] == 0xABCD1234


def test_jalr_clears_lsb() -> None:
    sim = run_asm_and_sim("""
        addi x1, x0, 13
        jalr x2, x1, 0
        addi x3, x0, 99
    target:
        addi x4, x0, 55
    halt:
        j    halt
    """)
    # Target address 13 & ~1 = 12 (the 4th instruction: addi x4, x0, 55)
    assert sim.regs[2] == 8
    assert sim.regs[3] == 0
    assert sim.regs[4] == 55


def test_assembler_rejects_bad_reg() -> None:
    with pytest.raises(ValueError):
        assembler.assemble("addi x99, x0, 1")


def test_assembler_rejects_out_of_range_imm() -> None:
    with pytest.raises(ValueError):
        assembler.assemble("addi x1, x0, 4096")


@pytest.mark.parametrize("prog,expected_mem0,expected_x10", [
    ("isa_test", 1, 42),
    ("hazard_test", 1, 123),
    ("fibonacci", 0, 89),
    ("array_sum", 10, 70),
    ("bubble_sort", -18, -18),
    ("calculator", 21, 6),
])
def test_repository_programs_golden(prog: str, expected_mem0: int, expected_x10: int) -> None:
    hex_path = ROOT / "programs" / f"{prog}.hex"
    assert hex_path.exists(), f"Missing assembled file: {hex_path}"
    words = rv32i_sim.load_hex(hex_path)
    sim = rv32i_sim.RV32ISim(words)
    sim.run(max_steps=500)
    assert sim.halted, f"{prog} did not halt cleanly"
    assert sim.regs[0] == 0
    assert rv32i_sim.s32(sim._lw(0)) == expected_mem0
    assert rv32i_sim.s32(sim.regs[10]) == expected_x10


def test_static_rtl_check() -> None:
    res = subprocess.run([sys.executable, str(ROOT / "scripts" / "check_rtl.py")],
                         capture_output=True, text=True, cwd=str(ROOT))
    assert res.returncode == 0, res.stdout + res.stderr


@pytest.mark.parametrize("prog", ["isa_test", "hazard_test", "fibonacci", "array_sum", "bubble_sort", "calculator"])
def test_iverilog_rtl_simulation(prog: str) -> None:
    iverilog = find_tool("iverilog")
    vvp = find_tool("vvp")
    if not iverilog or not vvp:
        pytest.skip("iverilog/vvp not installed")

    env = os.environ.copy()
    env["PATH"] = str(Path(iverilog).parent) + os.pathsep + env.get("PATH", "")

    sc_vvp = ROOT / "simulation" / "single_cycle.vvp"
    pipe_vvp = ROOT / "simulation" / "pipeline.vvp"
    if not sc_vvp.exists() or not pipe_vvp.exists():
        common = sorted((ROOT / "rtl/common").glob("*.v"))
        pipeline = sorted((ROOT / "rtl/pipeline").glob("*.v"))
        for output, rtl, top, tb in [
            (sc_vvp, common, "riscv_single_cycle_top", "tb_riscv_single_cycle"),
            (pipe_vvp, common + pipeline, "riscv_pipeline_top", "tb_riscv_pipeline"),
        ]:
            result = subprocess.run(
                [iverilog, "-g2001", "-Irtl/include", "-o", str(output),
                 *map(str, rtl), f"rtl/core/{top}.v", f"testbench/{tb}.v"],
                cwd=ROOT, capture_output=True, text=True,
            )
            assert result.returncode == 0, result.stdout + result.stderr

    cycles = "400" if prog == "bubble_sort" else "250"
    pcycles = "650" if prog == "bubble_sort" else "350"

    r_sc = subprocess.run(
        [vvp, str(sc_vvp), f"+PROG={prog}", f"+HEX=programs/{prog}.hex", f"+CYCLES={cycles}"],
        capture_output=True, text=True, cwd=str(ROOT), env=env,
    )
    assert r_sc.returncode == 0 and "[PASS]" in r_sc.stdout, r_sc.stdout + r_sc.stderr

    r_pipe = subprocess.run(
        [vvp, str(pipe_vvp), f"+PROG={prog}", f"+HEX=programs/{prog}.hex", f"+CYCLES={pcycles}"],
        capture_output=True, text=True, cwd=str(ROOT), env=env,
    )
    assert r_pipe.returncode == 0 and "[PASS]" in r_pipe.stdout, r_pipe.stdout + r_pipe.stderr


@pytest.mark.parametrize("source", ["lui x1, 0x100000", "auipc x1, -524289", "li x1, 0x100000000"])
def test_assembler_rejects_overflow(source):
    with pytest.raises(ValueError):
        assembler.assemble(source)
