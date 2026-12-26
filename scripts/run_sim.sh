#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

mkdir -p simulation results results/golden_traces

PROGRAMS=(isa_test hazard_test fibonacci array_sum bubble_sort calculator)
COMMON_RTL=(
  rtl/common/program_counter.v
  rtl/common/instruction_memory.v
  rtl/common/instruction_decoder.v
  rtl/common/register_file.v
  rtl/common/immediate_generator.v
  rtl/common/alu.v
  rtl/common/control_unit.v
  rtl/common/branch_comparator.v
  rtl/common/data_memory.v
  rtl/common/writeback_mux.v
)
PIPE_RTL=(
  rtl/pipeline/if_id_reg.v
  rtl/pipeline/id_ex_reg.v
  rtl/pipeline/ex_mem_reg.v
  rtl/pipeline/mem_wb_reg.v
  rtl/pipeline/forwarding_unit.v
  rtl/pipeline/hazard_detection_unit.v
)

assemble() {
  for p in "${PROGRAMS[@]}"; do
    python3 scripts/assembler.py "programs/${p}.s" -o "programs/${p}.hex"
  done
}

golden() {
  assemble
  for p in "${PROGRAMS[@]}"; do
    python3 scripts/rv32i_sim.py "programs/${p}.hex" --trace-out "results/golden_traces/${p}.trace.txt"
  done
}

sim() {
  assemble
  iverilog -g2001 -Wall -Irtl/include -o simulation/single_cycle.vvp \
    "${COMMON_RTL[@]}" rtl/core/riscv_single_cycle_top.v testbench/tb_riscv_single_cycle.v
  iverilog -g2001 -Wall -Irtl/include -o simulation/pipeline.vvp \
    "${COMMON_RTL[@]}" "${PIPE_RTL[@]}" rtl/core/riscv_pipeline_top.v testbench/tb_riscv_pipeline.v

  for p in "${PROGRAMS[@]}"; do
    cycles=250
    pcycles=350
    if [[ "$p" == "bubble_sort" ]]; then
      cycles=400
      pcycles=650
    fi
    vvp simulation/single_cycle.vvp "+PROG=${p}" "+HEX=programs/${p}.hex" \
      "+VCD=simulation/sc_${p}.vcd" "+TRACE=results/sc_${p}.trace.txt" "+CYCLES=${cycles}" \
      | tee "results/sc_${p}.log"
    vvp simulation/pipeline.vvp "+PROG=${p}" "+HEX=programs/${p}.hex" \
      "+VCD=simulation/pipe_${p}.vcd" "+TRACE=results/pipe_${p}.trace.txt" "+CYCLES=${pcycles}" \
      | tee "results/pipe_${p}.log"
  done
}

lint() {
  verilator --lint-only -Wall -Wno-UNUSED -Wno-UNDRIVEN -Irtl/include \
    --top-module riscv_single_cycle_top "${COMMON_RTL[@]}" rtl/core/riscv_single_cycle_top.v
  verilator --lint-only -Wall -Wno-UNUSED -Wno-UNDRIVEN -Irtl/include \
    --top-module riscv_pipeline_top "${COMMON_RTL[@]}" "${PIPE_RTL[@]}" rtl/core/riscv_pipeline_top.v
}

synth() {
  yosys -s scripts/synth_yosys.ys
}

case "${1:-all}" in
  assemble) assemble ;;
  golden) golden ;;
  check) python3 scripts/check_rtl.py ;;
  sim) sim ;;
  lint) lint ;;
  synth) synth ;;
  all) python3 scripts/check_rtl.py; golden; sim; lint; synth ;;
  *) echo "Usage: $0 {assemble|golden|check|sim|lint|synth|all}"; exit 1 ;;
esac
