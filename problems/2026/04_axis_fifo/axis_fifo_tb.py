import logging
from random import getrandbits, randint

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, ClockCycles

from cocotbext.axi import AxiStreamBus, AxiStreamSource, AxiStreamSink

DATA_BYTES = 4
DEPTH = 8
NR_ITERS = 1000

TIMEOUT = 100000


def gen_rnd_bit(n):
    while True:
        yield randint(0, n - 1) == 0


class TB:
    def __init__(self, dut):
        self.dut = dut

        logging.getLogger("cocotb.axis_fifo.s_axis").setLevel(logging.WARNING)
        self.tx = AxiStreamSource(
            AxiStreamBus.from_prefix(dut, "s_axis"),
            dut.clk,
            dut.rst_n,
            reset_active_level=False
        )

        logging.getLogger("cocotb.axis_fifo.m_axis").setLevel(logging.WARNING)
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

    async def write(self, data):
        for x in data:
            await self.tx.send(x.to_bytes(DATA_BYTES, 'little'))

    async def compare(self, data):
        for i, x in enumerate(data):
            pkt = (await self.rx.recv()).tdata
            y = int.from_bytes(pkt, 'little')
            assert y == x, f"#{i}: dut={y:#x} golden={x:#x}"


async def run(dut, idle=False, backpressure=False):
    tb = TB(dut)

    if idle:
        tb.tx.set_pause_generator(gen_rnd_bit(2))
    if backpressure:
        tb.rx.set_pause_generator(gen_rnd_bit(2))

    await tb.reset()

    data = [getrandbits(8 * DATA_BYTES) for _ in range(NR_ITERS)]

    cocotb.start_soon(tb.write(data))
    await tb.compare(data)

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
async def full(dut):
    tb = TB(dut)
    await tb.reset()

    data = [getrandbits(8 * DATA_BYTES) for _ in range(2 * DEPTH)]

    tb.rx.pause = True
    cocotb.start_soon(tb.write(data))
    await ClockCycles(dut.clk, 4 * DEPTH)

    assert dut.s_axis_tready.value == 0, "FIFO is not full"
    assert dut.m_axis_tvalid.value == 1

    tb.rx.pause = False
    await tb.compare(data)

    assert tb.tx.empty()
    assert tb.rx.empty()
