#!/usr/bin/env bash
# Independent timed RTL simulation using the existing self-checking testbenches.
set -euo pipefail
cd "$(dirname "$0")/.."
if command -v verilator >/dev/null; then
  tool=(verilator)
else
  tool=(python3 -m verilator)
fi
mkdir -p results/independent simulation
for mode in single_cycle pipeline; do
  extra=()
  if [[ "$mode" == pipeline ]]; then extra=(rtl/pipeline/*.v); fi
  "${tool[@]}" --lint-only -Wall -Wno-UNUSED -Wno-UNDRIVEN -Irtl/include \
    --top-module "riscv_${mode}_top" rtl/common/*.v "${extra[@]}" "rtl/core/riscv_${mode}_top.v"
  "${tool[@]}" --binary --timing --trace -Wno-fatal -j 4 --Mdir "simulation/obj_$mode" \
    -Irtl/include --top-module "tb_riscv_$mode" rtl/common/*.v "${extra[@]}" \
    "rtl/core/riscv_${mode}_top.v" "testbench/tb_riscv_$mode.v"
  for p in isa_test hazard_test fibonacci array_sum bubble_sort calculator; do
    cycles=350
    if [[ "$p" == bubble_sort ]]; then cycles=650; fi
    "simulation/obj_$mode/Vtb_riscv_$mode" "+PROG=$p" "+HEX=programs/$p.hex" \
      "+VCD=simulation/verilator-$mode-$p.vcd" "+TRACE=results/independent/$mode-$p.trace.txt" \
      "+CYCLES=$cycles" | tee "results/independent/$mode-$p.log"
    grep -Fq '[PASS]' "results/independent/$mode-$p.log"
  done
done
