from random import Random

import cocotb
from cocotb.triggers import Timer
from cocotb_tools.runner import get_runner


def signed(x):
    return x if x < 2**31 else x - 2**32


@cocotb.test()
async def arithmetic(dut):
    rng = Random(130)
    edges = [0, 1, 31, 32, 0x7fffffff, 0x80000000, 0xffffffff]
    pairs = [(a, b) for a in edges for b in edges]
    pairs.extend((rng.getrandbits(32), rng.getrandbits(32)) for _ in range(256))
    for a, b in pairs:
        dut.a.value, dut.b.value = a, b
        sh = b % 32
        expected = {
            0: a+b, 8: a-b, 1: a << sh, 2: signed(a) < signed(b),
            3: a < b, 4: a ^ b, 5: a >> sh, 13: signed(a) >> sh,
            6: a | b, 7: a & b,
        }
        for op, result in expected.items():
            dut.op.value = op
            await Timer(1, unit="ns")
            assert int(dut.y.value) == result & 0xffffffff, (op, a, b)


if __name__ == "__main__":
    runner = get_runner("icarus")
    runner.build(sources=["rtl/rv32_alu.v"], hdl_toplevel="rv32_alu",
                 build_dir="build/sim", timescale=("1ns", "1ps"))
    runner.test(hdl_toplevel="rv32_alu", test_module="test_alu")
