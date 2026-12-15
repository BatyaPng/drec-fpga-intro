import logging
from random import getrandbits, random

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, ClockCycles

from cocotbext.axi import AxiBus, AxiRam

SIZE = 4
A_WIDTH = 16
A_BYTES = A_WIDTH // 8
C_BYTES = 8
AXI_BYTES = SIZE * C_BYTES
R_LEN = SIZE * SIZE * A_BYTES // AXI_BYTES
W_LEN = SIZE * SIZE * C_BYTES // AXI_BYTES
NR_TESTS = 30

A_BASE = 0x0000
B_BASE = 0x4000
C_BASE = 0x8000
STRIDE = 0x100
RAM_SIZE = 0x10000

TIMEOUT = 100000


def gen_pause(thr):
    while True:
        yield random() >= thr


def gen_matrix(max_val=False):
    return [[(1 << A_WIDTH) - 1 if max_val else getrandbits(A_WIDTH) for _ in range(SIZE)] for _ in range(SIZE)]


def matmul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(SIZE)) for j in range(SIZE)] for i in range(SIZE)]


def pack(rows, nbytes):
    return b''.join(v.to_bytes(nbytes, 'little') for row in rows for v in row)


def unpack(data, nbytes):
    vals = [int.from_bytes(data[k * nbytes:(k + 1) * nbytes], 'little') for k in range(SIZE * SIZE)]
    return [vals[i * SIZE:(i + 1) * SIZE] for i in range(SIZE)]


def weights(b):
    return [[b[k][SIZE - 1 - n] for k in range(SIZE)] for n in range(SIZE)]


class TB:
    def __init__(self, dut):
        self.dut = dut

        logging.getLogger("cocotb.sa_axi.m_axi").setLevel(logging.WARNING)
        self.ram = AxiRam(
            AxiBus.from_prefix(dut, "m_axi"),
            dut.clk,
            dut.rst_n,
            reset_active_level=False,
            size=RAM_SIZE
        )

        dut.i_b_vld.setimmediatevalue(0)
        dut.i_b_addr.setimmediatevalue(0)
        dut.i_ac_vld.setimmediatevalue(0)
        dut.i_a_addr.setimmediatevalue(0)
        dut.i_c_addr.setimmediatevalue(0)
        dut.i_done_rdy.setimmediatevalue(0)

        self.done_thr = 1.0

        cocotb.start_soon(Clock(dut.clk, 1, units="ns").start())

    async def reset(self):
        self.dut.rst_n.setimmediatevalue(0)
        await RisingEdge(self.dut.clk)
        await RisingEdge(self.dut.clk)
        self.dut.rst_n.value = 1
        await RisingEdge(self.dut.clk)

    async def send(self, vld, rdy):
        vld.value = 1
        while True:
            await RisingEdge(self.dut.clk)
            if rdy.value:
                break
        vld.value = 0

    async def write(self, t, b):
        self.ram.write(B_BASE + t * STRIDE, pack(weights(b), A_BYTES))
        self.dut.i_b_addr.value = B_BASE + t * STRIDE
        await self.send(self.dut.i_b_vld, self.dut.o_b_rdy)

    async def compute(self, t, a):
        self.ram.write(A_BASE + t * STRIDE, pack(a, A_BYTES))
        self.dut.i_a_addr.value = A_BASE + t * STRIDE
        self.dut.i_c_addr.value = C_BASE + t * STRIDE
        await self.send(self.dut.i_ac_vld, self.dut.o_ac_rdy)

    def backpressure(self, rd=False, wr=False, thr=0.5):
        if rd:
            self.ram.read_if.ar_channel.set_pause_generator(gen_pause(thr))
            self.ram.read_if.r_channel.set_pause_generator(gen_pause(thr))
        if wr:
            self.ram.write_if.aw_channel.set_pause_generator(gen_pause(thr))
            self.ram.write_if.w_channel.set_pause_generator(gen_pause(thr))
            self.ram.write_if.b_channel.set_pause_generator(gen_pause(thr))
            self.done_thr = thr

    async def compare(self, t, c):
        while True:
            self.dut.i_done_rdy.value = random() < self.done_thr
            await RisingEdge(self.dut.clk)
            if self.dut.o_done_vld.value and self.dut.i_done_rdy.value:
                break
        self.dut.i_done_rdy.value = 0

        res = unpack(self.ram.read(C_BASE + t * STRIDE, SIZE * SIZE * C_BYTES), C_BYTES)
        assert res == c, f"test {t}: dut={res} golden={c}"

    async def drive(self, tests, reuse):
        for t, (a, b, _) in enumerate(tests):
            if not reuse or t == 0:
                await self.write(t, b)
            await self.compute(t, a)

    async def check(self, tests):
        for t, (_, _, c) in enumerate(tests):
            await self.compare(t, c)


def gen_tests(reuse=False):
    b0 = gen_matrix()
    tests = []
    for t in range(NR_TESTS):
        a = gen_matrix(t == 0 and not reuse)
        b = b0 if reuse else gen_matrix(t == 0)
        tests.append((a, b, matmul(a, b)))
    return tests


async def run(dut, rd=False, wr=False, thr=0.5, reuse=False):
    tb = TB(dut)
    tb.backpressure(rd, wr, thr)
    await tb.reset()

    tests = gen_tests(reuse)

    cocotb.start_soon(tb.drive(tests, reuse))
    await tb.check(tests)


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def simple(dut):
    await run(dut)


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def idle(dut):
    await run(dut, rd=True)


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def backpressure(dut):
    await run(dut, wr=True)


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def stress(dut):
    await run(dut, rd=True, wr=True, thr=0.1)


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def reuse(dut):
    await run(dut, reuse=True)


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def stream(dut):
    tb = TB(dut)
    await tb.reset()
    tests = gen_tests(reuse=True)
    cocotb.start_soon(tb.drive(tests, True))
    check = cocotb.start_soon(tb.check(tests))

    total_rows = (len(tests) + 1) * SIZE
    rows = 0
    w_count = 0
    while w_count < len(tests) * W_LEN:
        await RisingEdge(dut.clk)
        if dut.sa_vld.value and dut.sa_rdy.value:
            assert dut.sa_we.value == (rows < SIZE)
            rows += 1
        elif 0 < rows < total_rows:
            assert False, f"input bubble after row {rows}"

        if dut.m_axi_wvalid.value and dut.m_axi_wready.value:
            w_count += 1
            assert dut.m_axi_wlast.value == (w_count % W_LEN == 0)
        elif w_count:
            assert False, f"output bubble after {w_count} W transfers"

    assert rows == total_rows
    await check


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def overlap(dut):
    tb = TB(dut)
    await tb.reset()
    tests = gen_tests()[:2]

    tb.ram.read_if.r_channel.pause = True
    tb.ram.write_if.b_channel.pause = True
    cocotb.start_soon(tb.drive(tests, False))

    addrs = []
    for _ in range(10):
        await RisingEdge(dut.clk)
        if dut.m_axi_arvalid.value and dut.m_axi_arready.value:
            assert dut.m_axi_arlen.value == R_LEN - 1
            assert 1 << int(dut.m_axi_arsize.value) == AXI_BYTES
            addrs.append(int(dut.m_axi_araddr.value))
    assert addrs == [B_BASE, A_BASE, B_BASE + STRIDE, A_BASE + STRIDE], f"unexpected outstanding reads: {addrs}"
    tb.ram.read_if.r_channel.pause = False

    w_count = 0
    gap = 0
    for _ in range(100):
        await RisingEdge(dut.clk)
        assert not dut.o_done_vld.value, "Done before B response"
        if dut.m_axi_wvalid.value and dut.m_axi_wready.value:
            w_count += 1
            assert dut.m_axi_wlast.value == (w_count % W_LEN == 0)
            if w_count == 2 * W_LEN:
                break
        elif w_count:
            assert w_count == W_LEN, f"bubble after {w_count} W transfers"
            gap += 1
    assert w_count == 2 * W_LEN, f"only {w_count} W transfers while B is stalled"
    assert gap == SIZE, f"unexpected gap between results: {gap}"

    tb.ram.write_if.b_channel.pause = False
    await tb.check(tests)


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def data_before_addr(dut):
    tb = TB(dut)
    await tb.reset()
    tests = gen_tests()[:2]

    tb.ram.write_if.w_channel.queue_occupancy_limit = 2 * W_LEN
    tb.ram.write_if.aw_channel.pause = True
    cocotb.start_soon(tb.drive(tests, False))
    w_count = 0
    for _ in range(80):
        await RisingEdge(dut.clk)
        if dut.m_axi_wvalid.value and dut.m_axi_wready.value:
            w_count += 1
        if w_count:
            assert dut.m_axi_awlen.value == W_LEN - 1
            assert 1 << int(dut.m_axi_awsize.value) == AXI_BYTES
            assert dut.m_axi_awvalid.value and dut.m_axi_awaddr.value == C_BASE
    assert w_count == W_LEN, f"unexpected W transfers before AW: {w_count}"
    tb.ram.write_if.aw_channel.pause = False
    await tb.check(tests)


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def stall(dut):
    tb = TB(dut)
    await tb.reset()

    tests = gen_tests()

    tb.ram.write_if.w_channel.pause = True
    cocotb.start_soon(tb.drive(tests, False))
    await ClockCycles(dut.clk, 200)

    assert dut.m_axi_wvalid.value == 1, "no write data pending while W is stalled"
    assert dut.m_axi_rready.value == 0, "reads still accepted while W is stalled"

    tb.ram.write_if.w_channel.pause = False
    await tb.check(tests)
