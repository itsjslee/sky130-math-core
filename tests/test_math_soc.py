"""End-to-end CPU and memory-mapped math checks through the UI simulator."""
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from app.server import simulate_cpu


def check():
    add = simulate_cpu([0x00500093, 0x00700113, 0x002081b3, 0x00100073], 6)
    assert add[-1]["regs"][3] == "0000000C"
    assert add[-1]["halted"] == 1

    # x1=0x1000, x2=42, sw to RAM, lw back to x3, ebreak.
    memory = simulate_cpu([0x000010b7, 0x02a00113, 0x0020a023, 0x0000a183, 0x00100073], 7)
    assert memory[-1]["regs"][3] == "0000002A"

    # Taken BEQ skips the first write to x2.
    branch = simulate_cpu([0x00000093, 0x00008463, 0x00700113, 0x00900113, 0x00100073], 7)
    assert branch[-1]["regs"][2] == "00000009"

    # x1=0x2000; x2=(cmd 8 << 16) | 0x4000; store, wait, read low/high.
    cordic = simulate_cpu([0x000020b7, 0x00084137, 0x0020a023] + [0x00000013] * 19 +
                          [0x0040a203, 0x0080a283, 0x00100073], 30)
    assert cordic[-1]["regs"][4] == "00000000"
    assert cordic[-1]["regs"][5] == "00004000"
    assert cordic[-1]["halted"] == 1
    print("math_soc PASS")


if __name__ == "__main__":
    check()
