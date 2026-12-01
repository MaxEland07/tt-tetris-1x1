# SPDX-License-Identifier: Apache-2.0
#
# Quick checks that also run on the gate-level netlist. The long gameplay
# comparison against the original 1x2 design is in equiv/.

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles, FallingEdge, RisingEdge
from cocotb.utils import get_sim_time

CLK_NS = 40  # 25 MHz pixel clock


async def start(dut):
    cocotb.start_soon(Clock(dut.clk, CLK_NS, unit="ns").start())
    dut.ena.value = 1
    dut.ui_in.value = 0
    dut.uio_in.value = 0
    dut.rst_n.value = 0
    await ClockCycles(dut.clk, 10)
    dut.rst_n.value = 1


def clocks():
    return round(get_sim_time("ns") / CLK_NS)


@cocotb.test()
async def test_outputs_known(dut):
    await start(dut)
    await ClockCycles(dut.clk, 100)
    assert dut.uo_out.value.is_resolvable, "uo_out has X or Z bits"
    assert int(dut.uio_out.value) == 0
    assert int(dut.uio_oe.value) == 0


@cocotb.test()
async def test_hsync_timing(dut):
    await start(dut)
    await FallingEdge(dut.hsync)
    for _ in range(3):
        t0 = clocks()
        await RisingEdge(dut.hsync)
        assert clocks() - t0 == 96, "hsync must be low for 96 clocks"
        await FallingEdge(dut.hsync)
        assert clocks() - t0 == 800, "a line must be 800 clocks"


@cocotb.test()
async def test_picture(dut):
    """Walk the first lines that contain the well and the falling block."""
    await start(dut)
    # hsync falls at the end of line 0; 45 more puts us at the end of line 45
    for _ in range(46):
        await FallingEdge(dut.hsync)
    row = []
    for _ in range(800):  # one full line, starting 1 clock into the sync pulse
        await FallingEdge(dut.clk)
        assert dut.uo_out.value.is_resolvable
        row.append(int(dut.uo_out.value) & 0x77)
    red, white = 0x11, 0x77
    sync_and_porch = row[:140]
    assert not any(sync_and_porch), "no colour may be driven during blanking"
    assert row.count(red) == 10, "line 46 must show the 10-pixel-wide falling block"
    i = row.index(red)
    assert row[i:i + 10] == [red] * 10
    assert row[i - 50:i] == [white] * 50, "the block starts in column 5 of the well"
    assert row[i - 54:i - 50] == [0] * 4, "the well has a 4-pixel black wall"
