import logging
from random import getrandbits, randint

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, ClockCycles

from cocotbext.axi import AxiStreamBus, AxiStreamSource, AxiStreamSink

SIZE = 4
A_WIDTH = 16
C_WIDTH = 2 * A_WIDTH + (SIZE - 1).bit_length()
IN_BYTES = (SIZE * A_WIDTH + 1 + 7) // 8
OUT_BYTES = SIZE * C_WIDTH // 8
NR_TESTS = 30

TIMEOUT = 100000


def gen_rnd_bit(n):
    while True:
        yield randint(0, n - 1) == 0


def gen_matrices(max_val=False):
    a = [[(1 << A_WIDTH) - 1 if max_val else getrandbits(A_WIDTH) for _ in range(SIZE)] for _ in range(SIZE)]
    b = [[(1 << A_WIDTH) - 1 if max_val else getrandbits(A_WIDTH) for _ in range(SIZE)] for _ in range(SIZE)]
    c = [[sum(a[i][k] * b[k][j] for k in range(SIZE)) for j in range(SIZE)] for i in range(SIZE)]
    return a, b, c


def pack(we, vec):
    x = we << (SIZE * A_WIDTH)
    for k, v in enumerate(vec):
        x |= v << (k * A_WIDTH)
    return x.to_bytes(IN_BYTES, 'little')


def unpack(data):
    x = int.from_bytes(data, 'little')
    return [(x >> (k * C_WIDTH)) & ((1 << C_WIDTH) - 1) for k in range(SIZE)]


class TB:
    def __init__(self, dut):
        self.dut = dut

        logging.getLogger("cocotb.sa_stub.s_axis").setLevel(logging.WARNING)
        self.tx = AxiStreamSource(
            AxiStreamBus.from_prefix(dut, "s_axis"),
            dut.clk,
            dut.rst_n,
            reset_active_level=False
        )

        logging.getLogger("cocotb.sa_stub.m_axis").setLevel(logging.WARNING)
        self.rx = AxiStreamSink(
            AxiStreamBus.from_prefix(dut, "m_axis"),
            dut.clk,
            dut.rst_n,
            reset_active_level=False
        )

        cocotb.start_soon(Clock(dut.clk, 1, units="ns").start())

    async def reset(self):
        self.dut.rst_n.setimmediatevalue(0)
        await RisingEdge(self.dut.clk)
        await RisingEdge(self.dut.clk)
        self.dut.rst_n.value = 1
        await RisingEdge(self.dut.clk)

    async def write(self, b):
        for n in range(SIZE):
            await self.tx.send(pack(1, [b[k][SIZE - 1 - n] for k in range(SIZE)]))

    async def compute(self, a):
        for i in range(SIZE):
            await self.tx.send(pack(0, a[i]))

    async def send(self, tests):
        for a, b, _ in tests:
            await self.write(b)
            await self.compute(a)

    async def compare(self, tests):
        for t, (_, _, c) in enumerate(tests):
            for i in range(SIZE):
                row = unpack((await self.rx.recv()).tdata)
                assert row == c[i], f"test {t} row {i}: dut={row} golden={c[i]}"


async def run(dut, idle=False, backpressure=False):
    tb = TB(dut)

    if idle:
        tb.tx.set_pause_generator(gen_rnd_bit(2))
    if backpressure:
        tb.rx.set_pause_generator(gen_rnd_bit(2))

    await tb.reset()

    tests = [gen_matrices(t == 0) for t in range(NR_TESTS)]

    cocotb.start_soon(tb.send(tests))
    await tb.compare(tests)

    assert tb.tx.empty()
    assert tb.rx.empty()


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def simple(dut):
    await run(dut)


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def idle(dut):
    await run(dut, idle=True)


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def backpressure(dut):
    await run(dut, backpressure=True)


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def stress(dut):
    await run(dut, idle=True, backpressure=True)


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def stall(dut):
    tb = TB(dut)
    await tb.reset()

    tests = [gen_matrices() for _ in range(NR_TESTS)]

    tb.rx.pause = True
    cocotb.start_soon(tb.send(tests))
    await ClockCycles(dut.clk, 200)

    assert dut.s_axis_tready.value == 0, "sa still accepts input while output is stalled"
    assert dut.m_axis_tvalid.value == 1

    tb.rx.pause = False
    await tb.compare(tests)

    assert tb.tx.empty()
    assert tb.rx.empty()
