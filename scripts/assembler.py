#!/usr/bin/env python3
"""
Two-pass RV32I Assembler (MIT License, Copyright (c) 2025 EE-VLSI).
Converts RV32I assembly (.s) files into 32-bit hex images (.hex) suitable
for Verilog $readmemh and the golden reference simulator.
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path
from typing import Dict, List, Tuple

REG_MAP: Dict[str, int] = {
    **{f"x{i}": i for i in range(32)},
    "zero": 0, "ra": 1, "sp": 2, "gp": 3, "tp": 4,
    "t0": 5, "t1": 6, "t2": 7,
    "s0": 8, "fp": 8, "s1": 9,
    "a0": 10, "a1": 11, "a2": 12, "a3": 13,
    "a4": 14, "a5": 15, "a6": 16, "a7": 17,
    "s2": 18, "s3": 19, "s4": 20, "s5": 21,
    "s6": 22, "s7": 23, "s8": 24, "s9": 25,
    "s10": 26, "s11": 27,
    "t3": 28, "t4": 29, "t5": 30, "t6": 31,
}


def parse_reg(tok: str) -> int:
    key = tok.strip().lower()
    if key not in REG_MAP:
        raise ValueError(f"Unknown register: {tok!r}")
    return REG_MAP[key]


def parse_imm(tok: str, labels: Dict[str, int], pc: int, is_pc_rel: bool = False) -> int:
    s = tok.strip()
    if s in labels:
        val = labels[s]
        return val - pc if is_pc_rel else val
    try:
        return int(s, 0)
    except ValueError as exc:
        raise ValueError(f"Invalid immediate or undefined label: {tok!r}") from exc


def parse_mem_operand(tok: str) -> Tuple[str, str]:
    m = re.match(r"^\s*([^()]+?)\s*\(\s*([^()]+?)\s*\)\s*$", tok)
    if not m:
        raise ValueError(f"Invalid memory operand: {tok!r}")
    return m.group(1).strip(), m.group(2).strip()


def check_signed_range(val: int, bits: int, name: str) -> int:
    lo = -(1 << (bits - 1))
    hi = (1 << (bits - 1)) - 1
    if not (lo <= val <= hi):
        raise ValueError(f"{name} immediate {val} out of signed {bits}-bit range [{lo}, {hi}]")
    return val & ((1 << bits) - 1)


def enc_r(opcode: int, funct3: int, funct7: int, rd: int, rs1: int, rs2: int) -> int:
    return ((funct7 & 0x7F) << 25) | ((rs2 & 0x1F) << 20) | ((rs1 & 0x1F) << 15) | \
           ((funct3 & 0x7) << 12) | ((rd & 0x1F) << 7) | (opcode & 0x7F)


def enc_i(opcode: int, funct3: int, rd: int, rs1: int, imm: int) -> int:
    imm12 = check_signed_range(imm, 12, "I-type")
    return (imm12 << 20) | ((rs1 & 0x1F) << 15) | ((funct3 & 0x7) << 12) | \
           ((rd & 0x1F) << 7) | (opcode & 0x7F)


def enc_s(opcode: int, funct3: int, rs1: int, rs2: int, imm: int) -> int:
    imm12 = check_signed_range(imm, 12, "S-type")
    return (((imm12 >> 5) & 0x7F) << 25) | ((rs2 & 0x1F) << 20) | ((rs1 & 0x1F) << 15) | \
           ((funct3 & 0x7) << 12) | ((imm12 & 0x1F) << 7) | (opcode & 0x7F)


def enc_b(opcode: int, funct3: int, rs1: int, rs2: int, offset: int) -> int:
    if offset % 2 != 0:
        raise ValueError(f"Branch offset {offset} must be 2-byte aligned")
    imm13 = check_signed_range(offset, 13, "B-type")
    return (((imm13 >> 12) & 0x1) << 31) | (((imm13 >> 5) & 0x3F) << 25) | \
           ((rs2 & 0x1F) << 20) | ((rs1 & 0x1F) << 15) | ((funct3 & 0x7) << 12) | \
           (((imm13 >> 1) & 0xF) << 8) | (((imm13 >> 11) & 0x1) << 7) | (opcode & 0x7F)


def enc_u(opcode: int, rd: int, imm20: int) -> int:
    if not -(1 << 19) <= imm20 < (1 << 20):
        raise ValueError("U-type immediate is outside the 20-bit range")
    return ((imm20 & 0xFFFFF) << 12) | ((rd & 0x1F) << 7) | (opcode & 0x7F)


def enc_j(opcode: int, rd: int, offset: int) -> int:
    if offset % 2 != 0:
        raise ValueError(f"JAL offset {offset} must be 2-byte aligned")
    imm21 = check_signed_range(offset, 21, "J-type")
    return (((imm21 >> 20) & 0x1) << 31) | (((imm21 >> 1) & 0x3FF) << 21) | \
           (((imm21 >> 11) & 0x1) << 20) | (((imm21 >> 12) & 0xFF) << 12) | \
           ((rd & 0x1F) << 7) | (opcode & 0x7F)


def strip_comment(line: str) -> str:
    for marker in ("#", "//", ";"):
        idx = line.find(marker)
        if idx != -1:
            line = line[:idx]
    return line.strip()


def expand_pseudo(op: str, args: List[str]) -> List[Tuple[str, List[str]]]:
    if op == "nop":
        return [("addi", ["x0", "x0", "0"])]
    if op == "mv":
        return [("addi", [args[0], args[1], "0"])]
    if op == "not":
        return [("xori", [args[0], args[1], "-1"])]
    if op == "neg":
        return [("sub", [args[0], "x0", args[1]])]
    if op == "j":
        return [("jal", ["x0", args[0]])]
    if op == "jr":
        return [("jalr", ["x0", args[0], "0"])]
    if op == "ret":
        return [("jalr", ["x0", "ra", "0"])]
    if op == "beqz":
        return [("beq", [args[0], "x0", args[1]])]
    if op == "bnez":
        return [("bne", [args[0], "x0", args[1]])]
    if op == "bltz":
        return [("blt", [args[0], "x0", args[1]])]
    if op == "bgez":
        return [("bge", [args[0], "x0", args[1]])]
    if op == "bgt":
        return [("blt", [args[1], args[0], args[2]])]
    if op == "ble":
        return [("bge", [args[1], args[0], args[2]])]
    if op == "li":
        val = int(args[1], 0)
        if not -(1 << 31) <= val < (1 << 32):
            raise ValueError("li immediate is outside the 32-bit range")
        if -2048 <= val <= 2047:
            return [("addi", [args[0], "x0", str(val)])]
        val32 = val & 0xFFFFFFFF
        lo = val32 & 0xFFF
        if lo >= 0x800:
            lo_signed = lo - 0x1000
            hi = ((val32 >> 12) + 1) & 0xFFFFF
        else:
            lo_signed = lo
            hi = (val32 >> 12) & 0xFFFFF
        if lo_signed == 0:
            return [("lui", [args[0], hex(hi)])]
        return [("lui", [args[0], hex(hi)]), ("addi", [args[0], args[0], str(lo_signed)])]
    return [(op, args)]


R_TYPE = {
    "add":  (0b000, 0b0000000),
    "sub":  (0b000, 0b0100000),
    "sll":  (0b001, 0b0000000),
    "slt":  (0b010, 0b0000000),
    "sltu": (0b011, 0b0000000),
    "xor":  (0b100, 0b0000000),
    "srl":  (0b101, 0b0000000),
    "sra":  (0b101, 0b0100000),
    "or":   (0b110, 0b0000000),
    "and":  (0b111, 0b0000000),
}

I_ALU = {
    "addi":  0b000,
    "slti":  0b010,
    "sltiu": 0b011,
    "xori":  0b100,
    "ori":   0b110,
    "andi":  0b111,
}

I_SHIFT = {
    "slli": (0b001, 0b0000000),
    "srli": (0b101, 0b0000000),
    "srai": (0b101, 0b0100000),
}

LOADS = {"lb": 0b000, "lh": 0b001, "lw": 0b010, "lbu": 0b100, "lhu": 0b101}
STORES = {"sb": 0b000, "sh": 0b001, "sw": 0b010}
BRANCHES = {"beq": 0b000, "bne": 0b001, "blt": 0b100, "bge": 0b101, "bltu": 0b110, "bgeu": 0b111}


def encode_inst(op: str, args: List[str], pc: int, labels: Dict[str, int]) -> int:
    if op in R_TYPE:
        f3, f7 = R_TYPE[op]
        return enc_r(0b0110011, f3, f7, parse_reg(args[0]), parse_reg(args[1]), parse_reg(args[2]))
    if op in I_ALU:
        return enc_i(0b0010011, I_ALU[op], parse_reg(args[0]), parse_reg(args[1]), parse_imm(args[2], labels, pc))
    if op in I_SHIFT:
        f3, f7 = I_SHIFT[op]
        shamt = parse_imm(args[2], labels, pc)
        if not (0 <= shamt <= 31):
            raise ValueError(f"Shift amount {shamt} out of range [0, 31]")
        return enc_r(0b0010011, f3, f7, parse_reg(args[0]), parse_reg(args[1]), shamt)
    if op in LOADS:
        off_tok, rs1_tok = parse_mem_operand(args[1])
        return enc_i(0b0000011, LOADS[op], parse_reg(args[0]), parse_reg(rs1_tok), parse_imm(off_tok, labels, pc))
    if op in STORES:
        off_tok, rs1_tok = parse_mem_operand(args[1])
        return enc_s(0b0100011, STORES[op], parse_reg(rs1_tok), parse_reg(args[0]), parse_imm(off_tok, labels, pc))
    if op in BRANCHES:
        off = parse_imm(args[2], labels, pc, is_pc_rel=True)
        return enc_b(0b1100011, BRANCHES[op], parse_reg(args[0]), parse_reg(args[1]), off)
    if op == "lui":
        return enc_u(0b0110111, parse_reg(args[0]), parse_imm(args[1], labels, pc))
    if op == "auipc":
        return enc_u(0b0010111, parse_reg(args[0]), parse_imm(args[1], labels, pc))
    if op == "jal":
        if len(args) == 1:
            rd, target = 1, args[0]
        else:
            rd, target = parse_reg(args[0]), args[1]
        off = parse_imm(target, labels, pc, is_pc_rel=True)
        return enc_j(0b1101111, rd, off)
    if op == "jalr":
        if len(args) == 2:
            off_tok, rs1_tok = parse_mem_operand(args[1])
            return enc_i(0b1100111, 0b000, parse_reg(args[0]), parse_reg(rs1_tok), parse_imm(off_tok, labels, pc))
        return enc_i(0b1100111, 0b000, parse_reg(args[0]), parse_reg(args[1]), parse_imm(args[2], labels, pc))
    if op == "fence":
        return 0x0000000F
    if op == "ecall":
        return 0x00000073
    if op == "ebreak":
        return 0x00100073
    raise ValueError(f"Unsupported instruction: {op!r}")


def assemble(source: str) -> Tuple[List[int], Dict[str, int], List[Tuple[int, int, str]]]:
    labels: Dict[str, int] = {}
    items: List[Tuple[int, str, List[str], str]] = []
    pc = 0

    for lineno, raw in enumerate(source.splitlines(), start=1):
        line = strip_comment(raw)
        if not line:
            continue
        while ":" in line:
            label, rest = line.split(":", 1)
            label = label.strip()
            if label in labels:
                raise ValueError(f"Line {lineno}: Duplicate label {label!r}")
            labels[label] = pc
            line = rest.strip()
        if not line:
            continue
        if line.startswith("."):
            continue
        parts = line.split(None, 1)
        op = parts[0].lower()
        args = [a.strip() for a in parts[1].split(",")] if len(parts) > 1 else []
        for eop, eargs in expand_pseudo(op, args):
            items.append((pc, eop, eargs, line))
            pc += 4

    words: List[int] = []
    listing: List[Tuple[int, int, str]] = []
    for ipc, eop, eargs, orig in items:
        word = encode_inst(eop, eargs, ipc, labels)
        words.append(word)
        listing.append((ipc, word, orig))
    return words, labels, listing


def main() -> int:
    parser = argparse.ArgumentParser(description="Two-pass RV32I Assembler")
    parser.add_argument("input", type=Path, help="Input assembly file (.s)")
    parser.add_argument("-o", "--output", type=Path, help="Output hex file (.hex)")
    parser.add_argument("--listing", action="store_true", help="Print disassembly listing")
    args = parser.parse_args()

    src = args.input.read_text(encoding="utf-8")
    words, labels, listing = assemble(src)
    out_path = args.output or args.input.with_suffix(".hex")
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text("\n".join(f"{w:08x}" for w in words) + "\n", encoding="utf-8")

    print(f"Assembled {args.input} -> {out_path} ({len(words)} instructions, {len(labels)} labels)")
    if args.listing:
        for ipc, word, orig in listing:
            print(f"  0x{ipc:08x}: {word:08x}  {orig}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
