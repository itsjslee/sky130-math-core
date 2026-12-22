I made a chip layout on a flight to Japan ✈️

Saw a weekend SKY130 build with AI and tried my own on a whim: 32-bit ALU + 3 CORDIC engines, Verilog → 48-pad layout. Core DRC/LVS clean; 30 MHz timing met.

Built with Codex. Code + GDS: https://github.com/itsjslee/sky130-math-core

---

Attach `docs/die.png` to the post. The image shows the probe layout; the CPU added later is RTL simulation only and is not in this layout. Optional follow-up reply:

"The most surprising tradeoff: clock gating cut estimated idle power from 2.61 mW to 0.144 mW, but added ~4% power under continuous load. The core still has 18 max slew violations, so this is an exploration layout, not tapeout signoff."
