# Sky130 Math Core

A small digital chip designed and laid out on an Apple Silicon Mac with open source tools. The integrated core contains a registered 32-bit RISC-V style ALU and three 16-bit fixed point sine/cosine CORDIC engines. A 16-bit command interface selects one engine at a time. The final exploration layout adds 40 signal probe pads and eight supply pads around the core.

![Integrated die rendered from the final GDS](docs/die.png)

## What is implemented

| Block | Function | Result rate at 30 MHz |
| --- | --- | ---: |
| ALU | ADD, SUB, shifts, signed and unsigned comparison, bitwise operations | One operation per command |
| Iterative CORDIC | Sine and cosine with 16 shared rotation cycles | One pair per 17 cycles |
| Pipelined CORDIC | Sixteen rotation stages | One pair per cycle after filling |
| Clock gated pipeline | Pipelined CORDIC with 17 SKY130 integrated clock gates | One pair per cycle after filling |
| `math_core` | Shared 16-bit command, data, status and result interface | One outstanding command |

The integrated command interface accepts one outstanding request. It therefore does not expose the pipelines' peak streaming throughput. There is no complete RISC-V CPU, memory, embedded FPGA, scan chain or package design in this repository.

## Reproduce

Use a Mac with Homebrew, Docker Desktop and uv. The verified environment used Python 3.12, Icarus Verilog 13.0, Yosys 0.72, LibreLane 3.0.19 in its ARM64 container, and SKY130A PDK revision `8afc8346a57fe1ab7934ba5a6056ea8b43078e71`. These versions are a known working combination.

```sh
brew install icarus-verilog yosys
uv venv --python 3.12 .venv
uv pip install --python .venv/bin/python -r requirements.txt
.venv/bin/ciel enable --pdk sky130 -l sky130_fd_sc_hd -l sky130_fd_io 8afc8346a57fe1ab7934ba5a6056ea8b43078e71
docker pull --platform linux/arm64 ghcr.io/librelane/librelane:3.0.19
make check cordic-gated math-core
LAYOUT_CONFIG=math_core.json scripts/layout
```

The last command writes a new directory in `runs/`. To add the probe pads to a completed core run, pass that directory to the three scripts below.

```sh
.venv/bin/python scripts/probe_die.py runs/YOUR_RUN
.venv/bin/python scripts/check_probe.py runs/YOUR_RUN
scripts/probe_drc runs/YOUR_RUN
```

The pad script currently assumes the core is 690.170 × 700.890 µm, as placed in the included run. Changing the floorplan requires updating that script and rechecking the connections. The [`artifacts/integrated-die`](artifacts/integrated-die) directory includes the generated GDS, pad map and metrics from the measured run.

## Results from the included runs

| Metric | Iterative | Pipelined | Clock gated pipeline | Integrated core |
| --- | ---: | ---: | ---: | ---: |
| Core footprint, mm² | 0.0388 | 0.2167 | 0.2183 | 0.4838 |
| Worst setup slack, ns | 16.299 | 15.880 | 15.298 | 12.921 |
| Worst hold slack, ns | 0.022 | 0.096 | 0.084 | 0.078 |
| Magic DRC, KLayout DRC, core LVS errors | 0 | 0 | 0 | 0 |
| Maximum slew violations | 0 | 0 | 0 | 18 |

The assembled probe GDS spans 1.2 × 1.2 mm. A KLayout DRC run reported zero markers and an M2–M5 extraction check connected all 48 pads to 42 distinct nets. The core was routed at a 33.333 ns clock period. These results describe a layout, not fabricated or measured silicon.

### Power comparison

Post route OpenSTA estimates at nominal 1.8 V and 25 °C use simulated gate activity and extracted wire parasitics.

| Workload | Pipeline | Clock gated pipeline |
| --- | ---: | ---: |
| Idle power | 2.611 mW | 0.144 mW |
| One request every 17 cycles | 2.853 mW | 0.553 mW |
| Continuous requests | 6.654 mW | 6.938 mW |

The clock gated version reduced estimated idle power by 94.5%. At continuous throughput it consumed 4.3% more power. The estimates omit delay induced glitches, external circuitry and package effects.

## Interface

`rst` is a synchronous active high reset. Present `cmd` and `din` before a rising edge, then return `cmd` to zero. A new computation clears `valid`. Completion raises `valid` and clears `busy`. A command presented during `busy` is ignored. The CORDIC returns signed sine in the high result half and cosine in the low half, each divided by 16384 for a real value. The input phase is one turn divided into 65536 steps.

| `cmd` | Action |
| --- | --- |
| 0 | Idle, read low result half |
| 1, 2 | Load operand A low, high half |
| 3, 4 | Load operand B low, high half |
| 5 | Execute ALU, with operation in `din[3:0]` |
| 6 | Execute iterative CORDIC |
| 7 | Execute pipelined CORDIC |
| 8 | Execute clock gated CORDIC |
| 9 | Read high result half |

The ALU result updates two edges after the execute command. The CORDIC result updates after 17 edges. For a 90° CORDIC request, issue command 8 with `din=0x4000`, wait for `valid`, then read low and high halves. They should be approximately zero and `0x4000`.

## Verification and limits

- The CORDIC tests cover all 65,536 phases against Python sine/cosine and compare all outputs of the streaming and clock gated variants bit for bit.
- The integrated RTL and routed gate netlist passed the command interface tests.
- The integrated core passed Magic DRC, KLayout DRC and LVS. The probe assembly passed KLayout DRC and the metal connectivity check.
- The integrated core still has 18 maximum slew violations. Timing analysis excludes the added pad wiring.
- The perimeter uses `sky130_ef_io__bare_pad` cells. It has no ESD protection, I/O drivers, level conversion, seal ring, package qualification or full chip transistor level LVS. It is a probe layout for exploration, not a tapeout signoff package.

## Project map

- `rtl/` contains the synthesizable blocks and integrated top level.
- `tests/` contains RTL, gate and mathematical verification.
- `scripts/` runs physical design, assembles and checks pads, and estimates power.
- `*.json` files set physical implementation constraints.
- `artifacts/integrated-die/` contains the public GDS and measured metrics.

This work was developed with Codex assistance. Architectural choices, simulation results and physical checks should be reviewed independently before fabrication.
