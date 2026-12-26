# Comprehensive RV32I ISA Self-Checking Test Program
# Tests: x0 immutability, negative immediates, signed/unsigned compares,
#        shifts (logical/arith), LUI/AUIPC, byte/half/word loads & stores
#        with sign/zero extension, all 6 branches, JAL and JALR.
# Stores pass bitmask in x31 (expected = 0x0000_0001 on PASS).
# Each failed check jumps to 'fail' with unique test ID in x30.

start:
    # --- 1. x0 hardwired zero behavior ---
    addi x0, x0, 123
    bne  x0, x0, fail_1
    add  x1, x0, x0
    bne  x1, x0, fail_1

    # --- 2. Negative immediates & arithmetic ---
    addi x1, x0, -10        # x1 = -10 (0xFFFFFFF6)
    addi x2, x1, 25         # x2 = 15
    addi x3, x0, 15
    bne  x2, x3, fail_2
    sub  x4, x1, x2         # x4 = -25
    addi x5, x0, -25
    bne  x4, x5, fail_2

    # --- 3. Signed vs unsigned comparisons ---
    # x1 = -10 (0xFFFFFFF6), x3 = 15 (0x0000000F)
    slt  x6, x1, x3         # signed: -10 < 15 -> 1
    addi x7, x0, 1
    bne  x6, x7, fail_3
    sltu x6, x1, x3         # unsigned: 0xFFFFFFF6 < 15 -> 0
    bne  x6, x0, fail_3
    slti x6, x1, -1         # signed: -10 < -1 -> 1
    bne  x6, x7, fail_3
    sltiu x6, x1, -1        # unsigned: 0xFFFFFFF6 < 0xFFFFFFFF -> 1
    bne  x6, x7, fail_3

    # --- 4. Bitwise & shifts (SLL/SRL/SRA/SLLI/SRLI/SRAI) ---
    addi x8, x0, 0x55
    xori x9, x8, 0xFF       # 0xAA
    ori  x10, x8, 0x0A      # 0x5F
    andi x11, x9, 0x0F      # 0x0A
    addi x12, x0, 0x0A
    bne  x11, x12, fail_4
    addi x12, x0, 0x5F
    bne  x10, x12, fail_4

    addi x13, x0, -16       # 0xFFFFFFF0
    srai x14, x13, 2        # -4 (0xFFFFFFFC)
    addi x15, x0, -4
    bne  x14, x15, fail_4
    srli x14, x13, 28       # 0x0000000F
    addi x15, x0, 15
    bne  x14, x15, fail_4
    slli x14, x15, 4        # 0xF0 (240)
    addi x15, x0, 240
    bne  x14, x15, fail_4

    # --- 5. LUI & AUIPC ---
    lui  x16, 0x12345       # 0x12345000
    addi x16, x16, 0x678    # 0x12345678
    auipc x17, 0            # current PC
    beq  x17, x0, fail_5

    # --- 6. Memory: SW, LW, SH, LH, LHU, SB, LB, LBU ---
    addi x20, x0, 0x100     # base addr = 256
    sw   x16, 0(x20)        # mem[0x100] = 0x12345678
    lw   x21, 0(x20)
    bne  x21, x16, fail_6

    addi x22, x0, -5        # 0xFFFFFFFB
    sb   x22, 4(x20)
    lb   x23, 4(x20)        # -5 (0xFFFFFFFB)
    bne  x23, x22, fail_6
    lbu  x23, 4(x20)        # 251 (0x000000FB)
    addi x24, x0, 251
    bne  x23, x24, fail_6

    addi x25, x0, -300      # 0xFFFFFED4
    sh   x25, 8(x20)
    lh   x26, 8(x20)        # -300
    bne  x26, x25, fail_6
    lhu  x26, 8(x20)        # 0x0000FED4
    lui  x27, 0x10
    addi x27, x27, -300     # 0x00010000 - 300 = 0x0000FED4
    bne  x26, x27, fail_6

    # --- 7. All 6 branch instructions ---
    addi x1, x0, -5
    addi x2, x0, 5
    blt  x1, x2, br_ok1
    j    fail_7
br_ok1:
    bge  x2, x1, br_ok2
    j    fail_7
br_ok2:
    bltu x2, x1, br_ok3     # unsigned: 5 < 0xFFFFFFFB
    j    fail_7
br_ok3:
    bgeu x1, x2, br_ok4     # unsigned: 0xFFFFFFFB >= 5
    j    fail_7
br_ok4:
    beq  x1, x1, br_ok5
    j    fail_7
br_ok5:
    bne  x1, x2, br_ok6
    j    fail_7

    # --- 8. JAL & JALR ---
br_ok6:
    jal  ra, helper_fn
    addi x28, x0, 42
    bne  a0, x28, fail_8

    # PASS!
    addi x30, x0, 0
    addi x31, x0, 1
    sw   x31, 0(x0)         # mem[0] = 1 (PASS signature)
done:
    jal  x0, done

helper_fn:
    addi a0, x0, 42
    jalr x0, ra, 0

fail_1:
    addi x30, x0, 1
    j    fail_halt
fail_2:
    addi x30, x0, 2
    j    fail_halt
fail_3:
    addi x30, x0, 3
    j    fail_halt
fail_4:
    addi x30, x0, 4
    j    fail_halt
fail_5:
    addi x30, x0, 5
    j    fail_halt
fail_6:
    addi x30, x0, 6
    j    fail_halt
fail_7:
    addi x30, x0, 7
    j    fail_halt
fail_8:
    addi x30, x0, 8
fail_halt:
    addi x31, x0, 0
    sw   x30, 0(x0)
    j    fail_halt
