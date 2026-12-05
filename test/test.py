# SPDX-FileCopyrightText: © 2024 Tiny Tapeout
# SPDX-License-Identifier: Apache-2.0

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles, FallingEdge, with_timeout
from cocotb.utils import get_sim_time

CLK_PERIOD_NS = 40

@cocotb.test()
async def test_project(dut):
    dut._log.info("Start")

    # Set the clock period to 40 ns (25 MHz)
    clock = Clock(dut.clk, CLK_PERIOD_NS, unit="ns")
    cocotb.start_soon(clock.start())

    # Reset
    dut._log.info("Reset")
    dut.ena.value = 1
    dut.ui_in.value = 0
    dut.uio_in.value = 0
    dut.rst_n.value = 0
    await ClockCycles(dut.clk, 10)
    
    dut.rst_n.value = 1
    assert dut.qspi_cs.value == 1

    # Initial delay
    dut._log.info("Test initial delay")

    t0 = get_sim_time("ns")
    await with_timeout(FallingEdge(dut.qspi_cs), 30, "ms")
    cycles = (get_sim_time("ns") - t0) / CLK_PERIOD_NS
    dut._log.info(f"CS fell after {cycles:.0f} cycles")
    assert 2**19 - 4 <= cycles <= 2**19 + 4

    await ClockCycles(dut.clk, 1)
    # assert dut.uo_out[5] == 0