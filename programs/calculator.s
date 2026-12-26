# Arithmetic & Logical Calculator
# Computes operations on A = 27 (x1) and B = -6 (x2) and stores results
# sequentially in DMEM[0x00..0x24]:
#   [0x00] A + B  = 21
#   [0x04] A - B  = 33
#   [0x08] A & B  = 26
#   [0x0C] A | B  = -5
#   [0x10] A ^ B  = -31
#   [0x14] A << 2 = 108
#   [0x18] A >> 2 (logical) = 6
#   [0x1C] B >>> 1 (arith)  = -3
#   [0x20] (B < A) signed   = 1
#   [0x24] (B < A) unsigned = 0

main:
    addi x1, x0, 27         # A = 27
    addi x2, x0, -6         # B = -6
    addi x3, x0, 0          # base addr = 0

    add  x4, x1, x2         # 21
    sw   x4, 0(x3)

    sub  x5, x1, x2         # 33
    sw   x5, 4(x3)

    and  x6, x1, x2         # 26
    sw   x6, 8(x3)

    or   x7, x1, x2         # -5
    sw   x7, 12(x3)

    xor  x8, x1, x2         # -31
    sw   x8, 16(x3)

    slli x9, x1, 2          # 108
    sw   x9, 20(x3)

    srli x10, x1, 2         # 6
    sw   x10, 24(x3)

    srai x11, x2, 1         # -3
    sw   x11, 28(x3)

    slt  x12, x2, x1        # 1
    sw   x12, 32(x3)

    sltu x13, x2, x1        # 0
    sw   x13, 36(x3)

halt:
    j    halt
