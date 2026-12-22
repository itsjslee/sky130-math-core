What can you build with an AI coding partner on a flight? ✈️

I used Codex and an open source ASIC flow on my Apple Silicon Mac to take a small math chip from Verilog to a SKY130 layout. It started with a 32-bit ALU and grew into three sine/cosine CORDIC engines, including an iterative design, a 16-stage pipeline, and a clock gated pipeline. I then integrated all four blocks behind a shared command interface and added a 48-pad perimeter.

The physical results taught me something useful. Clock gating reduced the pipeline's estimated idle power from 2.61 mW to 0.144 mW. Under continuous input, the gated version consumed 6.94 mW versus 6.65 mW, showing the overhead of the extra clock circuitry. The integrated core meets a 30 MHz timing target and passed core DRC and LVS. The assembled probe layout passed a KLayout DRC check.

Tools included Yosys, Icarus Verilog, LibreLane/OpenROAD, SKY130 and KLayout. Codex wrote much of the RTL, tests, scripts and documentation. I set the goals, asked questions, reviewed results and checked the tradeoffs. Having built a custom chip for EECS 427, it was fun to explore how far I could get with an automated flow.

This is a layout exploration, not fabricated silicon. The integrated core still has 18 maximum slew violations, and the bare probe pads need ESD protection and full chip signoff before tapeout.

Source and layout: [repository link]

#ASIC #VLSI #OpenSourceEDA #SKY130 #RISCv #HardwareDesign
