#!/usr/bin/env python3
"""
Golden RV32I ISA Reference Simulator (MIT License, Copyright (c) 2025 EE-VLSI).
Executes hex machine code images emitted by assembler.py and produces:
  - Architectural instruction traces
  - Register file final dumps
  - Data memory dumps
Used as the golden reference to cross-check RTL simulation testbenches.
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path
from typing import List, Tuple


def s32(x: int) -> int:
    x &= 0xFFFFFFFF
    return x - 0x100000000 if x & 0x80000000 else x


def u32(x: int) -> int:
    return x & 0xFFFFFFFF


def sext(val: int, bits: int) -> int:
    sign = 1 << (bits - 1)
    val &= (1 << bits) - 1
    return val - (1 << bits) if (val & sign) else val


class RV32ISim:
    def __init__(self, imem_words: List[int], dmem_bytes: int = 4096) -> None:
        self.imem = imem_words
        self.dmem = bytearray(dmem_bytes)
        self.regs = [0] * 32
        self.pc = 0
        self.trace: List[str] = []
        self.halted = False
        self.steps = 0

    def _lb(self, addr: int) -> int:
        return sext(self.dmem[addr % len(self.dmem)], 8)

    def _lbu(self, addr: int) -> int:
        return self.dmem[addr % len(self.dmem)]

    def _lh(self, addr: int) -> int:
        a = addr % len(self.dmem)
        return sext(self.dmem[a] | (self.dmem[(a + 1) % len(self.dmem)] << 8), 16)

    def _lhu(self, addr: int) -> int:
        a = addr % len(self.dmem)
        return self.dmem[a] | (self.dmem[(a + 1) % len(self.dmem)] << 8)

    def _lw(self, addr: int) -> int:
        a = addr % len(self.dmem)
        return (
            self.dmem[a]
            | (self.dmem[(a + 1) % len(self.dmem)] << 8)
            | (self.dmem[(a + 2) % len(self.dmem)] << 16)
            | (self.dmem[(a + 3) % len(self.dmem)] << 24)
        )

    def _sb(self, addr: int, val: int) -> None:
        self.dmem[addr % len(self.dmem)] = val & 0xFF

    def _sh(self, addr: int, val: int) -> None:
        a = addr % len(self.dmem)
        self.dmem[a] = val & 0xFF
        self.dmem[(a + 1) % len(self.dmem)] = (val >> 8) & 0xFF

    def _sw(self, addr: int, val: int) -> None:
        a = addr % len(self.dmem)
        for i in range(4):
            self.dmem[(a + i) % len(self.dmem)] = (val >> (8 * i)) & 0xFF

    def step(self) -> bool:
        idx = self.pc >> 2
        if idx < 0 or idx >= len(self.imem):
            self.halted = True
            return False

        inst = self.imem[idx]
        opcode = inst & 0x7F
        rd = (inst >> 7) & 0x1F
        funct3 = (inst >> 12) & 0x7
        rs1 = (inst >> 15) & 0x1F
        rs2 = (inst >> 20) & 0x1F
        funct7 = (inst >> 25) & 0x7F

        v1 = self.regs[rs1]
        v2 = self.regs[rs2]
        next_pc = u32(self.pc + 4)
        wb_info = ""

        def write_rd(val: int) -> None:
            nonlocal wb_info
            v = u32(val)
            if rd != 0:
                self.regs[rd] = v
            wb_info = f" x{rd}<=0x{v:08x}"

        if opcode == 0b0110111:  # LUI
            write_rd(inst & 0xFFFFF000)
        elif opcode == 0b0010111:  # AUIPC
            write_rd(self.pc + (inst & 0xFFFFF000))
        elif opcode == 0b1101111:  # JAL
            imm = sext(
                (((inst >> 31) & 1) << 20)
                | (((inst >> 12) & 0xFF) << 12)
                | (((inst >> 20) & 1) << 11)
                | (((inst >> 21) & 0x3FF) << 1),
                21,
            )
            write_rd(next_pc)
            target = u32(self.pc + imm)
            if target == self.pc:
                self.halted = True
            next_pc = target
        elif opcode == 0b1100111:  # JALR
            imm = sext((inst >> 20) & 0xFFF, 12)
            write_rd(next_pc)
            next_pc = u32((v1 + imm) & ~1)
        elif opcode == 0b1100011:  # BRANCH
            imm = sext(
                (((inst >> 31) & 1) << 12)
                | (((inst >> 7) & 1) << 11)
                | (((inst >> 25) & 0x3F) << 5)
                | (((inst >> 8) & 0xF) << 1),
                13,
            )
            taken = False
            if funct3 == 0:
                taken = v1 == v2
            elif funct3 == 1:
                taken = v1 != v2
            elif funct3 == 4:
                taken = s32(v1) < s32(v2)
            elif funct3 == 5:
                taken = s32(v1) >= s32(v2)
            elif funct3 == 6:
                taken = v1 < v2
            elif funct3 == 7:
                taken = v1 >= v2
            if taken:
                next_pc = u32(self.pc + imm)
                wb_info = f" br->0x{next_pc:08x}"
        elif opcode == 0b0000011:  # LOAD
            imm = sext((inst >> 20) & 0xFFF, 12)
            addr = u32(v1 + imm)
            if funct3 == 0:
                write_rd(self._lb(addr))
            elif funct3 == 1:
                write_rd(self._lh(addr))
            elif funct3 == 2:
                write_rd(self._lw(addr))
            elif funct3 == 4:
                write_rd(self._lbu(addr))
            elif funct3 == 5:
                write_rd(self._lhu(addr))
            else:
                raise ValueError(f"Illegal load funct3={funct3}")
        elif opcode == 0b0100011:  # STORE
            imm = sext((((inst >> 25) & 0x7F) << 5) | ((inst >> 7) & 0x1F), 12)
            addr = u32(v1 + imm)
            if funct3 == 0:
                self._sb(addr, v2)
            elif funct3 == 1:
                self._sh(addr, v2)
            elif funct3 == 2:
                self._sw(addr, v2)
            else:
                raise ValueError(f"Illegal store funct3={funct3}")
            wb_info = f" mem[0x{addr:04x}]<=0x{v2:08x}"
        elif opcode == 0b0010011:  # OP-IMM
            imm = sext((inst >> 20) & 0xFFF, 12)
            shamt = rs2
            if funct3 == 0:
                write_rd(v1 + imm)
            elif funct3 == 2:
                write_rd(1 if s32(v1) < imm else 0)
            elif funct3 == 3:
                write_rd(1 if v1 < u32(imm) else 0)
            elif funct3 == 4:
                write_rd(v1 ^ u32(imm))
            elif funct3 == 6:
                write_rd(v1 | u32(imm))
            elif funct3 == 7:
                write_rd(v1 & u32(imm))
            elif funct3 == 1 and funct7 == 0:
                write_rd(v1 << shamt)
            elif funct3 == 5 and funct7 == 0:
                write_rd(v1 >> shamt)
            elif funct3 == 5 and funct7 == 0x20:
                write_rd(s32(v1) >> shamt)
            else:
                raise ValueError(f"Illegal OP-IMM inst 0x{inst:08x}")
        elif opcode == 0b0110011:  # OP
            shamt = v2 & 0x1F
            if funct3 == 0 and funct7 == 0:
                write_rd(v1 + v2)
            elif funct3 == 0 and funct7 == 0x20:
                write_rd(v1 - v2)
            elif funct3 == 1 and funct7 == 0:
                write_rd(v1 << shamt)
            elif funct3 == 2 and funct7 == 0:
                write_rd(1 if s32(v1) < s32(v2) else 0)
            elif funct3 == 3 and funct7 == 0:
                write_rd(1 if v1 < v2 else 0)
            elif funct3 == 4 and funct7 == 0:
                write_rd(v1 ^ v2)
            elif funct3 == 5 and funct7 == 0:
                write_rd(v1 >> shamt)
            elif funct3 == 5 and funct7 == 0x20:
                write_rd(s32(v1) >> shamt)
            elif funct3 == 6 and funct7 == 0:
                write_rd(v1 | v2)
            elif funct3 == 7 and funct7 == 0:
                write_rd(v1 & v2)
            else:
                raise ValueError(f"Illegal OP inst 0x{inst:08x}")
        elif opcode in (0b0001111, 0b1110011):  # FENCE / SYSTEM
            if opcode == 0b1110011:
                self.halted = True
        else:
            raise ValueError(f"Illegal opcode 0x{opcode:02x} at PC 0x{self.pc:08x}")

        self.regs[0] = 0
        self.trace.append(f"[{self.steps:04d}] pc=0x{self.pc:08x} inst=0x{inst:08x}{wb_info}")
        self.pc = next_pc
        self.steps += 1
        return not self.halted

    def run(self, max_steps: int = 2000) -> None:
        while self.steps < max_steps and not self.halted:
            self.step()

    def dump_dmem_words(self, start: int = 0, count: int = 16) -> List[Tuple[int, int]]:
        return [(start + 4 * i, self._lw(start + 4 * i)) for i in range(count)]


def load_hex(path: Path) -> List[int]:
    return [int(line.strip(), 16) for line in path.read_text(encoding="utf-8").splitlines() if line.strip()]


def main() -> int:
    parser = argparse.ArgumentParser(description="Golden RV32I ISA Reference Simulator")
    parser.add_argument("hex_file", type=Path, help="Input .hex program")
    parser.add_argument("--max-steps", type=int, default=2000)
    parser.add_argument("--trace-out", type=Path, help="Write instruction trace to file")
    parser.add_argument("--dmem-words", type=int, default=16, help="Number of DMEM words to print")
    args = parser.parse_args()

    words = load_hex(args.hex_file)
    sim = RV32ISim(words)
    sim.run(max_steps=args.max_steps)

    if args.trace_out:
        args.trace_out.parent.mkdir(parents=True, exist_ok=True)
        args.trace_out.write_text("\n".join(sim.trace) + "\n", encoding="utf-8")

    print(f"Executed {args.hex_file.name}: {sim.steps} instructions, halted={sim.halted}, final PC=0x{sim.pc:08x}")
    nonzero = [(i, sim.regs[i]) for i in range(32) if sim.regs[i] != 0]
    print("Non-zero registers:", ", ".join(f"x{i}=0x{v:08x} ({s32(v)})" for i, v in nonzero))
    dmem_dump = sim.dump_dmem_words(0, args.dmem_words)
    print("DMEM[0..]:", ", ".join(f"[0x{a:02x}]={s32(v)}" for a, v in dmem_dump))
    return 0


if __name__ == "__main__":
    sys.exit(main())
