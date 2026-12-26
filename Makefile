# Makefile for RV32I Single-Cycle and 5-Stage Pipelined Processor
# License: MIT (Copyright (c) 2025 EE-VLSI)

PYTHON    ?= python3
IVERILOG  ?= iverilog
VVP       ?= vvp
VERILATOR ?= verilator
YOSYS     ?= yosys
GTKWAVE   ?= gtkwave

PROGRAMS := isa_test hazard_test fibonacci array_sum bubble_sort calculator

COMMON_RTL := \
  rtl/common/program_counter.v \
  rtl/common/instruction_memory.v \
  rtl/common/instruction_decoder.v \
  rtl/common/register_file.v \
  rtl/common/immediate_generator.v \
  rtl/common/alu.v \
  rtl/common/control_unit.v \
  rtl/common/branch_comparator.v \
  rtl/common/data_memory.v \
  rtl/common/writeback_mux.v

PIPE_RTL := \
  rtl/pipeline/if_id_reg.v \
  rtl/pipeline/id_ex_reg.v \
  rtl/pipeline/ex_mem_reg.v \
  rtl/pipeline/mem_wb_reg.v \
  rtl/pipeline/forwarding_unit.v \
  rtl/pipeline/hazard_detection_unit.v

.PHONY: all check assemble golden sim lint synth wave clean

all: check golden sim lint synth

check:
	$(PYTHON) scripts/check_rtl.py

assemble:
	@for p in $(PROGRAMS); do \
		$(PYTHON) scripts/assembler.py programs/$$p.s -o programs/$$p.hex; \
	done

golden: assemble
	@mkdir -p results/golden_traces
	@for p in $(PROGRAMS); do \
		$(PYTHON) scripts/rv32i_sim.py programs/$$p.hex --trace-out results/golden_traces/$$p.trace.txt; \
	done

sim: assemble
	bash scripts/run_sim.sh sim

lint:
	$(VERILATOR) --lint-only -Wall -Wno-UNUSED -Wno-UNDRIVEN -Irtl/include \
		--top-module riscv_single_cycle_top $(COMMON_RTL) rtl/core/riscv_single_cycle_top.v
	$(VERILATOR) --lint-only -Wall -Wno-UNUSED -Wno-UNDRIVEN -Irtl/include \
		--top-module riscv_pipeline_top $(COMMON_RTL) $(PIPE_RTL) rtl/core/riscv_pipeline_top.v

synth:
	@mkdir -p results
	$(YOSYS) -s scripts/synth_yosys.ys

wave:
	$(GTKWAVE) simulation/pipe_hazard_test.vcd &

clean:
	rm -f simulation/*.vvp simulation/*.vcd results/*.log results/*.trace.txt results/synth_*.txt
