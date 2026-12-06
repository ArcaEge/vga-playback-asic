`default_nettype none
`timescale 1ns / 1ps

/* This testbench just instantiates the module and makes some convenient wires
   that can be driven / tested by the cocotb test.py.
*/
`ifdef LINT
`include "flash.sv"
`include "vga.sv"
`include "../src/project.sv"
`endif

module tb ();

  // Dump the signals to a FST file. You can view it with gtkwave or surfer.
  initial begin
    $dumpfile("tb.fst");
    $dumpvars(0, tb);
    #1;
  end

  reg clk;
  initial clk = 0;
  always #20 clk = ~clk;

  reg rst_n;
  reg ena;
  reg [7:0] ui_in;
  reg [7:0] uio_in;
  wire [7:0] uo_out;
  wire [7:0] uio_out;
  wire [7:0] uio_oe;

  wire qspi_cs = uo_out[5];
  wire qspi_sck = uo_out[6];
  wire qspi_mosi = uio_out[0];
  wire qspi_miso = uio_out[1];
  wire [3:0] qspi_io = uio_out[3:0];
  wire play = ui_in[0];

  wire red = uo_out[0];
  wire green = uo_out[1];
  wire blue = uo_out[2];
  wire hsync = uo_out[3];
  wire vsync = uo_out[4];

  qspi_flash_model flash (
      .sck   (qspi_sck),
      .cs_n  (qspi_cs),
      .io_in (uio_out[3:0]),
      .io_out(uio_in[3:0])
  );

  vga_monitor vga (.clk, .hsync, .vsync, .red, .green, .blue);

`ifdef GL_TEST
  wire VPWR = 1'b1;
  wire VGND = 1'b0;
`endif

  tt_um_arcaege_vgaplay user_project (

      // Include power ports for the Gate Level test:
`ifdef GL_TEST
      .VPWR(VPWR),
      .VGND(VGND),
`endif

      .ui_in  (ui_in),    // Dedicated inputs
      .uo_out (uo_out),   // Dedicated outputs
      .uio_in (uio_in),   // IOs: Input path
      .uio_out(uio_out),  // IOs: Output path
      .uio_oe (uio_oe),   // IOs: Enable path (active high: 0=input, 1=output)
      .ena    (ena),      // enable - goes high when design is selected
      .clk    (clk),      // clock
      .rst_n  (rst_n)     // not reset
  );

endmodule
