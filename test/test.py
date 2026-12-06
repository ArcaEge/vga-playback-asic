# SPDX-FileCopyrightText: © 2024 Tiny Tapeout
# SPDX-License-Identifier: Apache-2.0

import cocotb
# from cocotb.clock import Clock
from cocotb.triggers import ClockCycles, FallingEdge, RisingEdge, with_timeout
from cocotb.utils import get_sim_time
from PIL import Image
import hashlib

CLK_PERIOD_NS = 40
TEST_FRAME_COUNT = 16

HASH_DIGESTS = [
    "fef789d50fb691fa4f237687be479919",
    "680ae5f03f9640722ea36603e92f5161",
    "680ae5f03f9640722ea36603e92f5161",
    "1908d07833e0ad5d2d7174894f4c73d9",
    "1908d07833e0ad5d2d7174894f4c73d9",
    "8c37de9973fcf55770366a4f51c53427",
    "8c37de9973fcf55770366a4f51c53427",
    "f30a9b18d93fdd7e29d1ee999ca1cfd3",
    "f30a9b18d93fdd7e29d1ee999ca1cfd3",
    "4125483e082c1e3940cd33a7ab6f76e4",
    "4125483e082c1e3940cd33a7ab6f76e4",
    "d8b30c96a9e8277a83654e1fb3e449fe",
    "d8b30c96a9e8277a83654e1fb3e449fe",
    "46dc8a96646772ce774b0b2103ecca9d",
    "46dc8a96646772ce774b0b2103ecca9d",
    "1eff8674db491f3ba5d0f43a7daf8f9a",
]

@cocotb.test()
async def test_project(dut):
    dut._log.info("Start")

    # # Set the clock period to 40 ns (25 MHz)
    # clock = Clock(dut.clk, CLK_PERIOD_NS, unit="ns")
    # cocotb.start_soon(clock.start())
    # Not generating clock in cocotb (very slow)

    # Reset
    dut._log.info("Reset")
    dut.ena.value = 1
    dut.uio_in.value = 0
    dut.rst_n.value = 0
    dut.ui_in.value = 1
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

    # Flash wake
    dut._log.info("Test flash wake")
    await with_timeout(RisingEdge(dut.qspi_cs), 1, "ms")
    await ClockCycles(dut.clk, 1)
    assert dut.flash.flash_awake.value == 1

    # VGA
    dut._log.info("Test VGA")
    await with_timeout(FallingEdge(dut.qspi_cs), 2, "ms")
    await with_timeout(FallingEdge(dut.qspi_cs), 2, "ms")
    await with_timeout(ClockCycles(dut.vsync, TEST_FRAME_COUNT + 1), 500, "ms")
    
    dut._log.info(f"vga errors={dut.vga.errors.value} x_pixels={dut.vga.x_pixels.value}")
    dut._log.info(f"flash errors={dut.flash.errors.value} reads={dut.flash.reads.value}")
    
    assert dut.vga.errors.value == 0
    assert dut.flash.errors.value == 0
    
    dut._log.info("Checking frame hashes")

    for i in range(0, TEST_FRAME_COUNT):
        hash_func = hashlib.new("md5")
        
        with open("frames/frame_" + str(i) + ".ppm", 'rb') as file:
            while chunk := file.read(8192):
                hash_func.update(chunk)
        
        assert hash_func.hexdigest() == HASH_DIGESTS[i]
