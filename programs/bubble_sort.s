# In-Place Bubble Sort (6 signed integers)
# Initial array at DMEM[0x00..0x14]: [34, -5, 12, 0, 7, -18]
# Sorted array  at DMEM[0x00..0x14]: [-18, -5, 0, 7, 12, 34]

main:
    addi x1, x0, 0          # base addr = 0
    addi x2, x0, 34
    sw   x2, 0(x1)
    addi x2, x0, -5
    sw   x2, 4(x1)
    addi x2, x0, 12
    sw   x2, 8(x1)
    addi x2, x0, 0
    sw   x2, 12(x1)
    addi x2, x0, 7
    sw   x2, 16(x1)
    addi x2, x0, -18
    sw   x2, 20(x1)

    addi x3, x0, 5          # outer loop count = n - 1 = 5
outer_loop:
    beq  x3, x0, sort_done
    addi x4, x0, 0          # inner index j = 0
    addi x5, x0, 0          # ptr = base
inner_loop:
    beq  x4, x3, outer_next
    lw   x6, 0(x5)          # a[j]
    lw   x7, 4(x5)          # a[j+1]
    bge  x7, x6, no_swap    # if a[j+1] >= a[j], skip swap (signed)
    sw   x7, 0(x5)
    sw   x6, 4(x5)
no_swap:
    addi x5, x5, 4
    addi x4, x4, 1
    j    inner_loop

outer_next:
    addi x3, x3, -1
    j    outer_loop

sort_done:
    lw   x10, 0(x1)         # a0 = min (-18)
    lw   x11, 20(x1)        # a1 = max (34)
halt:
    j    halt
