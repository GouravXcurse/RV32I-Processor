# Array Summation
# Initializes a 6-element signed integer array at DMEM[0x00..0x14]:
#   [10, -3, 25, 8, -12, 42]
# Computes sum = 70, stores at DMEM[0x18] and in a0 (x10).

main:
    addi x1, x0, 0          # base addr = 0
    addi x2, x0, 10
    sw   x2, 0(x1)
    addi x2, x0, -3
    sw   x2, 4(x1)
    addi x2, x0, 25
    sw   x2, 8(x1)
    addi x2, x0, 8
    sw   x2, 12(x1)
    addi x2, x0, -12
    sw   x2, 16(x1)
    addi x2, x0, 42
    sw   x2, 20(x1)

    addi x3, x0, 0          # ptr = 0
    addi x4, x0, 6          # len = 6
    addi x5, x0, 0          # i = 0
    addi x10, x0, 0         # sum = 0

sum_loop:
    beq  x5, x4, sum_done
    lw   x6, 0(x3)
    add  x10, x10, x6
    addi x3, x3, 4
    addi x5, x5, 1
    j    sum_loop

sum_done:
    sw   x10, 24(x1)        # mem[0x18] = 70
halt:
    j    halt
