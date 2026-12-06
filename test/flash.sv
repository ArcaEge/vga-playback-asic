`timescale 1ns/1ps

module qspi_flash_model #(
    parameter DELAY_NS  = 10, // round trip delay
    parameter MEM_BYTES = 1 << 20,
    parameter MEMFILE   = "video_part.hex"
) (
    // from asic
    input  wire       sck,
    input  wire       cs_n,
    input  wire [3:0] io_in,
    output reg  [3:0] io_out = 4'hz
);
    reg [7:0] mem [0:MEM_BYTES-1];
    initial $readmemh(MEMFILE, mem);

    reg [7:0] cmd;
    reg [31:0] addr;
    integer bitc, idx;
    integer errors = 0, reads = 0;
    reg [31:0] last_addr;
    logic flash_awake = 0;

    always @(negedge cs_n) begin bitc = 0; cmd = 0; addr = 0; end
    always @(posedge cs_n) io_out <= 4'hz;

    always @(posedge sck) if (!cs_n) begin
        if (bitc < 8) cmd = {cmd[6:0], io_in[0]};
        else if (cmd == 8'h6C && bitc < 40) addr = {addr[30:0], io_in[0]};
        if (bitc < 40 && io_in[3:2] !== 2'b11) begin
            $display("ERROR: flash IO2/IO3 not HIGH in command phase");
            errors = errors + 1;
        end
        bitc = bitc + 1;
        if (bitc == 8 && cmd != 8'h6C && cmd != 8'hAB) begin
            $display("ERROR: unknown command on flash %h", cmd);
            errors = errors + 1;
        end
        if (bitc == 40 && cmd == 8'h6C) begin
            last_addr = addr;
            reads = reads + 1;
        end
        if (bitc == 8 && cmd == 8'hAB) begin
            flash_awake = 1;
        end
    end

    // data phase
    always @(negedge sck) if (!cs_n && cmd == 8'h6C && bitc >= 48) begin
        idx = bitc - 48;
        io_out <= #(DELAY_NS) (idx % 2 == 0) ? mem[addr + idx/2][7:4]
                                             : mem[addr + idx/2][3:0];
    end
endmodule