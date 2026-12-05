/*
 * Copyright (c) 2026 Arca Cengiz
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none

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
  wire qspi_cs, qspi_clk, qspi_clk_raw;
  wire [3:0] qspi_io_out, qspi_io_in, qspi_oe;
  wire vga_clock_mask;
  wire fetch_byte;
  wire [7:0] pixelbuf;
  wire [26:0] address;
  wire [26:0] current_address;
  wire address_jump;
  wire play;

  // Map wires to pins
  assign uo_out = {1'b0, qspi_clk, qspi_cs, vsync, hsync, blue, green, red};
  assign uio_out = {4'b0, qspi_io_out};
  assign uio_oe = {4'b0, qspi_oe};
  assign qspi_io_in = uio_in[3:0];
  assign play = ui_in[0];

  logic phase;

	always_ff @(posedge clk) begin
    if (!rst_n) phase <= 0;
		else phase <= ~phase;
	end

  `ifdef FPGA
    assign qspi_clk = qspi_clk_raw;
  `elsif SYNTHESIS
    (* keep *)
    gf180mcu_fd_sc_mcu7t5v0__clkbuf_16 sck_buf (
      .I(qspi_clk_raw),
      .Z(qspi_clk)
    );
  `else
    assign qspi_clk = qspi_clk_raw;
  `endif

  vgaplay_vga vga (.red, .green, .blue, .hsync, .vsync, .fetch_byte, .pixelbuf, .vga_clock_mask,
                    .address, .current_address, .address_jump, .phase, .play, .clk, .rst_n);
  vgaplay_qspi flash (.qspi_io_out, .qspi_io_in, .qspi_cs, .qspi_clk(qspi_clk_raw), .qspi_oe, .vga_clock_mask,
                      .fetch_byte, .pixelbuf, .address, .address_jump, .current_address, .phase, .clk, .rst_n);

  // List all unused inputs to prevent warnings
  wire _unused = &{ena, 1'b0};

endmodule
