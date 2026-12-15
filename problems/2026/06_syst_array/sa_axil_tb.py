import logging
from random import getrandbits, random

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, ClockCycles

from cocotbext.axi import AxiBus, AxiRam, AxiLiteBus, AxiLiteMaster

from SA.lib import AsyncCallbackSet
from SA.reg_model import RegModel

SIZE = 4
A_WIDTH = 16
A_BYTES = A_WIDTH // 8
C_BYTES = 8
NR_TESTS = 30

A_BASE = 0x0000
B_BASE = 0x4000
C_BASE = 0x8000
STRIDE = 0x100
RAM_SIZE = 0x10000

TIMEOUT = 1000000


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


def gen_tests(reuse=False):
    b0 = gen_matrix()
    tests = []
    for t in range(NR_TESTS):
        a = gen_matrix(t == 0 and not reuse)
        b = b0 if reuse else gen_matrix(t == 0)
        tests.append((a, b, matmul(a, b)))
    return tests


class TB:
    def __init__(self, dut):
        self.dut = dut

        logging.getLogger("cocotb.sa_axil.s_axil").setLevel(logging.WARNING)
        self.axil = AxiLiteMaster(
            AxiLiteBus.from_prefix(dut, "s_axil"),
            dut.clk,
            dut.rst_n,
            reset_active_level=False
        )
        self.regs = RegModel(callbacks=AsyncCallbackSet(read_callback=self.read_reg, write_callback=self.write_reg))

        logging.getLogger("cocotb.sa_axil.m_axi").setLevel(logging.WARNING)
        self.ram = AxiRam(
            AxiBus.from_prefix(dut, "m_axi"),
            dut.clk,
            dut.rst_n,
            reset_active_level=False,
            size=RAM_SIZE
        )

        self.done_delay = 0

        cocotb.start_soon(Clock(dut.clk, 1, units="ns").start())

    async def reset(self):
        self.dut.rst_n.setimmediatevalue(0)
        await RisingEdge(self.dut.clk)
        await RisingEdge(self.dut.clk)
        self.dut.rst_n.value = 1
        await RisingEdge(self.dut.clk)

    async def read_reg(self, addr, width, accesswidth):
        return await self.axil.read_dword(addr)

    async def write_reg(self, addr, width, accesswidth, data):
        await self.axil.write_dword(addr, data)

    async def wait_cmd(self):
        while await self.regs.Cmd.read():
            pass

    async def write(self, t, b):
        self.ram.write(B_BASE + t * STRIDE, pack(weights(b), A_BYTES))
        await self.wait_cmd()
        await self.regs.BAddr.Addr.write(B_BASE + t * STRIDE)
        await self.regs.Cmd.write_fields(LoadB=1)

    async def compute(self, t, a):
        self.ram.write(A_BASE + t * STRIDE, pack(a, A_BYTES))
        await self.wait_cmd()
        await self.regs.AAddr.Addr.write(A_BASE + t * STRIDE)
        await self.regs.CAddr.Addr.write(C_BASE + t * STRIDE)
        await self.regs.Cmd.write_fields(RunAC=1)

    def backpressure(self, rd=False, wr=False, ctl=False, thr=0.5):
        if rd:
            self.ram.read_if.ar_channel.set_pause_generator(gen_pause(thr))
            self.ram.read_if.r_channel.set_pause_generator(gen_pause(thr))
        if wr:
            self.ram.write_if.aw_channel.set_pause_generator(gen_pause(thr))
            self.ram.write_if.w_channel.set_pause_generator(gen_pause(thr))
            self.ram.write_if.b_channel.set_pause_generator(gen_pause(thr))
        if ctl:
            self.axil.write_if.aw_channel.set_pause_generator(gen_pause(thr))
            self.axil.write_if.w_channel.set_pause_generator(gen_pause(thr))
            self.axil.write_if.b_channel.set_pause_generator(gen_pause(thr))
            self.axil.read_if.ar_channel.set_pause_generator(gen_pause(thr))
            self.axil.read_if.r_channel.set_pause_generator(gen_pause(thr))

    async def compare(self, t, c):
        await ClockCycles(self.dut.clk, self.done_delay)
        while not await self.regs.Stat.Done.read():
            pass
        res = unpack(self.ram.read(C_BASE + t * STRIDE, SIZE * SIZE * C_BYTES), C_BYTES)
        await self.regs.Stat.write_fields(Done=1)
        assert res == c, f"test {t}: dut={res} golden={c}"

    async def drive(self, tests, reuse):
        for t, (a, b, _) in enumerate(tests):
            if not reuse or t == 0:
                await self.write(t, b)
            await self.compute(t, a)

    def submit(self, tests, reuse=False):
        for t, (a, b, _) in enumerate(tests):
            a_addr = A_BASE + t * STRIDE
            c_addr = C_BASE + t * STRIDE
            self.ram.write(a_addr, pack(a, A_BYTES))
            if not reuse or t == 0:
                b_addr = B_BASE + t * STRIDE
                self.ram.write(b_addr, pack(weights(b), A_BYTES))
                last = self.axil.init_write(self.regs.BAddr.address, pack([[b_addr, a_addr, c_addr, 3]], 4))
            else:
                last = self.axil.init_write(self.regs.AAddr.address, pack([[a_addr, c_addr, 2]], 4))
        return last

    async def check(self, tests):
        for t, (_, _, c) in enumerate(tests):
            await self.compare(t, c)


async def run(dut, rd=False, wr=False, ctl=False, thr=0.5, reuse=False, done_delay=0):
    tb = TB(dut)
    tb.backpressure(rd, wr, ctl, thr)
    tb.done_delay = done_delay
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
    await run(dut, rd=True, wr=True, ctl=True, thr=0.1)


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def reuse(dut):
    await run(dut, reuse=True)


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def slow_sw(dut):
    await run(dut, done_delay=200)


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def queued_commands(dut):
    tb = TB(dut)
    await tb.reset()
    tests = gen_tests()[:4]

    tb.ram.write_if.w_channel.pause = True
    await tb.drive(tests, False)
    assert await tb.regs.Cmd.read() == 0, "RunAC blocked by an earlier write"
    assert not await tb.regs.Stat.Done.read(), "Done while W is stalled"

    tb.ram.write_if.w_channel.pause = False
    responses = 0
    for _ in range(150):
        await RisingEdge(dut.clk)
        if dut.m_axi_bvalid.value and dut.m_axi_bready.value:
            responses += 1
    assert responses == len(tests), f"expected {len(tests)} responses, got {responses}"
    await tb.check(tests)
    assert not await tb.regs.Stat.Done.read(), "extra Done"


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def stall(dut):
    tb = TB(dut)
    await tb.reset()

    tests = gen_tests()

    tb.ram.write_if.w_channel.pause = True
    cocotb.start_soon(tb.drive(tests, False))
    await ClockCycles(dut.clk, 300)

    assert dut.m_axi_wvalid.value == 1, "no write data pending while W is stalled"
    assert dut.m_axi_rready.value == 0, "reads still accepted while W is stalled"

    tb.ram.write_if.w_channel.pause = False
    await tb.check(tests)


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def regs(dut):
    tb = TB(dut)
    await tb.reset()

    for reg in (tb.regs.BAddr, tb.regs.AAddr, tb.regs.CAddr):
        val = getrandbits(32)
        await reg.Addr.write(val)
        assert await reg.Addr.read() == val, f"{reg.inst_name} readback"
    assert await tb.regs.Cmd.read() == 0
    assert await tb.regs.Stat.read() == 0

    a, b = gen_matrix(), gen_matrix()

    tb.ram.read_if.ar_channel.pause = True
    await tb.write(0, b)
    await tb.compute(0, a)
    assert await tb.regs.Cmd.read() == 0, "RunAC not queued"
    await tb.regs.AAddr.Addr.write(A_BASE + STRIDE)
    await tb.regs.CAddr.Addr.write(C_BASE + STRIDE)

    tb.ram.read_if.ar_channel.pause = False
    await tb.compare(0, matmul(a, b))
    assert not await tb.regs.Stat.Done.read(), "Done not cleared by write 1"

    await tb.regs.AAddr.Addr.write(A_BASE)
    await tb.regs.CAddr.Addr.write(C_BASE)
    b = gen_matrix()
    tb.ram.write(B_BASE, pack(weights(b), A_BYTES))
    await tb.regs.Cmd.write_fields(LoadB=1, RunAC=1)
    await tb.compare(0, matmul(a, b))


async def check_stream(dut, reuse):
    tb = TB(dut)
    await tb.reset()
    tests = gen_tests(reuse)
    last = tb.submit(tests, reuse)

    sa = dut.u_sa_axi
    load_b = []
    for t in range(len(tests)):
        if not reuse or t == 0:
            load_b.extend([True] * SIZE)
        load_b.extend([False] * SIZE)

    rows = 0
    w_count = 0
    write_cycle = SIZE
    while w_count < len(tests) * SIZE:
        await RisingEdge(dut.clk)
        if sa.sa_vld.value and sa.sa_rdy.value:
            assert sa.sa_we.value == load_b[rows], f"wrong input type at row {rows}"
            rows += 1
        else:
            assert rows in (0, len(load_b)), f"input bubble after row {rows}"

        write = dut.m_axi_wvalid.value and dut.m_axi_wready.value
        if w_count or write:
            assert bool(write) == (not load_b[write_cycle]), f"unexpected W timing after {w_count} W transfers"
            write_cycle += 1
        if write:
            w_count += 1
            assert dut.m_axi_wlast.value == (w_count % SIZE == 0)

    assert rows == len(load_b)
    await last.wait()
    await tb.check(tests)
    assert not await tb.regs.Stat.Done.read(), "extra Done"


@cocotb.test(timeout_time=5000, timeout_unit="ns")
async def stream(dut):
    await check_stream(dut, False)


@cocotb.test(timeout_time=5000, timeout_unit="ns")
async def stream_reuse(dut):
    await check_stream(dut, True)


@cocotb.test(timeout_time=20000, timeout_unit="ns")
async def stream_stall(dut):
    tb = TB(dut)
    tb.backpressure(wr=True, ctl=True, thr=0.3)
    await tb.reset()
    tests = gen_tests()

    tb.ram.read_if.ar_channel.pause = True
    last = tb.submit(tests)
    await ClockCycles(dut.clk, 1000)
    assert not last.is_set(), "writes not throttled with a full command FIFO"
    assert not await tb.regs.Stat.Done.read(), "Done while AR is stalled"

    tb.ram.read_if.ar_channel.pause = False
    await last.wait()
    await tb.check(tests)
    assert not await tb.regs.Stat.Done.read(), "extra Done"
