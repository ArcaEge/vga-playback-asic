/*
 * Copyright (c) 2026 Arca Cengiz
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none
`include "./vga.sv"
`include "./qspi.sv"

module tt_um_arcaege_vgaplay (
    input  wire [7:0] ui_in,    // Dedicated inputs
    output wire [7:0] uo_out,   // Dedicated outputs
    input  wire [7:0] uio_in,   // IOs: Input path
    output wire [7:0] uio_out,  // IOs: Output path
    output wire [7:0] uio_oe,   // IOs: Enable path (active high: 0=input, 1=output)
    input  wire       ena,      // always 1 when the design is powered, so you can ignore it
    input  wire       clk,      // clock
    input  wire       rst_n     // reset_n - low to reset
);
  // Signal wires
  wire vsync, hsync, blue, green, red;
  wire vga_clk;
  wire qspi_cs, qspi_clk;
  wire [3:0] qspi_io_out, qspi_io_in, qspi_oe;

  // Map wires to pins
  assign uo_out = {1'b0, qspi_clk, qspi_cs, vsync, hsync, blue, green, red};
  assign uio_out = {4'b0, qspi_io_out};
  assign uio_oe = {4'b0, qspi_oe};
  assign qspi_io_in = uio_in[3:0];

  // Add one to the led register
	always_ff @(posedge clk) begin
		// led <= led + 1;
	end

  vgaplay_clock clock (.clk, .clki(vga_clk));

  wire flashclk;
  vgaplay_clock_div16 clock2 (.clk, .clki(flashclk));

  vgaplay_vga vga (.red, .green, .blue, .hsync, .vsync, .clk(vga_clk));
  vgaplay_qspi flash (.qspi_io_out, .qspi_io_in, .qspi_cs, .qspi_clk, .qspi_oe, .clk(flashclk));

  // List all unused inputs to prevent warnings
  wire _unused = &{ena, rst_n, 1'b0};

endmodule

// Clock (50MHz >> 1 = 25MHz)
module vgaplay_clock (input wire clk, output logic clki);
	// Count the clocks
	always @(posedge clk) clki <= clki + 1'b1;
endmodule

// Clock (50MHz >> 4)
module vgaplay_clock_div16 (input wire clk, output wire clki);
  logic [10:0] counter = 0;
  assign clki = counter[10];
	// Count the clocks
	always @(posedge clk) counter = counter + 1'b1;
endmodule