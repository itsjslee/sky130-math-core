set top $env(TOP)
set dir $env(FINAL)
read_liberty /pdk/sky130A/libs.ref/sky130_fd_sc_hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib
read_verilog $dir/nl/$top.nl.v
link_design $top
read_sdc $dir/sdc/$top.sdc
read_spef $dir/spef/nom/$top.nom.spef
set_propagated_clock [all_clocks]
read_vcd -scope tb/dut build/activity.vcd
report_power -digits 6
exit
