# Fibonacci Sequence (First 12 terms)
# Stores F(0)..F(11) at data memory addresses 0x00, 0x04, ..., 0x2C
# Expected: 0, 1, 1, 2, 3, 5, 8, 13, 21, 34, 55, 89
# Also leaves F(11)=89 in x10 (a0).

main:
    addi x1, x0, 0          # F(0) = 0
    addi x2, x0, 1          # F(1) = 1
    addi x3, x0, 0          # base addr = 0
    addi x4, x0, 12         # count = 12 terms
    addi x5, x0, 0          # index i = 0

fib_loop:
    beq  x5, x4, fib_done
    sw   x1, 0(x3)          # mem[addr] = F(i)
    addi x10, x1, 0         # track latest term in a0 (x10)
    add  x6, x1, x2         # next = F(i) + F(i+1)
    addi x1, x2, 0          # F(i) = F(i+1)
    addi x2, x6, 0          # F(i+1) = next
    addi x3, x3, 4          # addr += 4
    addi x5, x5, 1          # i += 1
    j    fib_loop

fib_done:
    j    fib_done
