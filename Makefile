.PHONY: check sim synth
check: sim synth
sim:
	.venv/bin/python tests/test_alu.py
synth:
	mkdir -p build
	yosys -q -l build/synthesis.log -p 'read_verilog rtl/rv32_alu.v; synth -top rv32_alu; check -assert; stat; write_json build/alu.json'

.PHONY: pipeline
check: pipeline
pipeline:
	mkdir -p build
	iverilog -g2012 -s alu_demo_tb -o build/demo rtl/*.v tests/alu_demo_tb.v
	vvp build/demo
	.venv/bin/python scripts/waves.py

.PHONY: cordic cordic-layout
check: cordic
cordic:
	mkdir -p build
	iverilog -g2012 -s cordic_tb -o build/cordic rtl/cordic.v tests/cordic_tb.sv
	vvp build/cordic
	.venv/bin/python tests/check_cordic.py
cordic-layout: cordic
	LAYOUT_CONFIG=cordic.json scripts/layout

.PHONY: cordic-pipe cordic-pipe-layout
check: cordic-pipe
cordic-pipe: cordic
	iverilog -g2012 -s cordic_pipe_tb -o build/pipe rtl/cordic_pipe.v tests/cordic_pipe_tb.sv
	vvp build/pipe
cordic-pipe-layout: cordic-pipe
	LAYOUT_CONFIG=cordic_pipe.json scripts/layout

SKY_VERILOG ?= $(HOME)/.ciel/sky130A/libs.ref/sky130_fd_sc_hd/verilog
.PHONY: cordic-gated cordic-gated-layout
cordic-gated: cordic
	iverilog -g2012 -DFUNCTIONAL -DUNIT_DELAY= -DTEST_GATED -s cordic_pipe_tb -o build/gated rtl/cordic_pipe.v rtl/cordic_gated.v tests/cordic_pipe_tb.sv "$(SKY_VERILOG)/primitives.v" "$(SKY_VERILOG)/sky130_fd_sc_hd.v"
	vvp build/gated
cordic-gated-layout: cordic-gated
	LAYOUT_CONFIG=cordic_gated.json scripts/layout

.PHONY: math-core math-layout
math-core: cordic
	iverilog -g2012 -DFUNCTIONAL -DUNIT_DELAY= -s math_core_tb -o build/math rtl/*.v tests/math_core_tb.sv "$(SKY_VERILOG)/primitives.v" "$(SKY_VERILOG)/sky130_fd_sc_hd.v"
	vvp build/math
math-layout: math-core
	LAYOUT_CONFIG=math_core.json scripts/layout
