# 5-Stage Pipeline Hazard Stress Test
# Exercises:
#   1. EX -> EX forwarding (back-to-back ALU dependencies)
#   2. MEM -> EX forwarding (distance-2 ALU dependencies)
#   3. WB -> ID internal bypass (distance-3 dependencies)
#   4. Load-use stall (LW immediately followed by dependent ADD/SUB/SW)
#   5. Taken branch flush & wrong-path cancellation
#   6. JAL / JALR forwarding & return address forwarding
# Final PASS indicator: x31 = 1, mem[0] = 1.

start:
    # 1. Back-to-back EX->EX forwarding chain
    addi x1, x0, 5          # x1 = 5
    addi x2, x1, 3          # x2 = 8  (EX->EX on x1)
    add  x3, x2, x1         # x3 = 13 (EX->EX on x2, MEM->EX on x1)
    sub  x4, x3, x2         # x4 = 5  (EX->EX on x3, MEM->EX on x2)
    addi x5, x0, 5
    bne  x4, x5, fail

    # 2. Load-use hazard (must stall 1 cycle, then forward)
    addi x10, x0, 0x80
    addi x11, x0, 77
    sw   x11, 0(x10)        # mem[0x80] = 77
    lw   x12, 0(x10)        # load x12 = 77
    add  x13, x12, x11      # immediate use! x13 = 154
    addi x14, x0, 154
    bne  x13, x14, fail

    # 3. Load-use followed by store data hazard
    lw   x15, 0(x10)        # x15 = 77
    sw   x15, 4(x10)        # mem[0x84] = 77 (must stall + forward to rs2)
    lw   x16, 4(x10)
    bne  x16, x11, fail

    # 4. LUI immediate forwarding
    lui  x17, 0x10
    addi x18, x17, 1        # EX->EX forward of LUI result (0x00010001)
    addi x19, x0, 1
    sub  x18, x18, x19      # 0x00010000
    bne  x18, x17, fail

    # 5. Taken branch flush: wrong-path instructions must NOT execute
    addi x20, x0, 99
    beq  x0, x0, skip_wrong
    addi x20, x0, 0         # must be flushed!
    addi x20, x0, 1         # must be flushed!
skip_wrong:
    addi x21, x0, 99
    bne  x20, x21, fail

    # 6. Branch using forwarded operands
    addi x22, x0, 10
    addi x23, x0, 10
    beq  x22, x23, br_fwd_ok
    j    fail
br_fwd_ok:

    # 7. JAL + JALR return
    jal  ra, func
    addi x24, x0, 123
    bne  a0, x24, fail

    # PASS
    addi x31, x0, 1
    sw   x31, 0(x0)
done:
    j    done

func:
    addi a0, x0, 123
    jalr x0, ra, 0

fail:
    addi x31, x0, 0
    sw   x31, 0(x0)
fail_loop:
    j    fail_loop
