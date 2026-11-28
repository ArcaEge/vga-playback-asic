/*
 * Copyright (c) 2026 Arca Cengiz
 * SPDX-License-Identifier: Apache-2.0
 */

module vgaplay_qspi (
    output wire [3:0] qspi_io_out,
    input wire [3:0] qspi_io_in,
    output logic [3:0] qspi_oe,
    output logic qspi_cs,
    output wire qspi_clk,
    input wire clk
);
    // Startup delay
    wire ready;
    wire ready_clk;
    assign ready_clk = clk & ready;
    vgaplay_qspi_startup_delay delay (.clk, .ready);

    // 0 = idle, 1 = start (1), 2 = start (2), 3 = transmit, 4 = dummy, 5 = receive, 6 = end, 7 = idle (end)
    logic [2:0] state = 0;
    logic qspi_clk_en = 0;

    logic [5:0] current_bit; 
    wire [39:0] out_bits;
    assign out_bits = {8'h6C, 32'h5};
    assign qspi_io_out = {3'b0, out_bits[current_bit]};

    assign qspi_clk = qspi_clk_en & clk;

    always_ff @(negedge ready_clk) begin
        case (state)
            0: state <= state + 1; // 1
            1: begin
                state <= state + 1; // 2
            end
            2: begin
                state <= state + 1; // 3
                qspi_oe <= 4'b1;
                qspi_clk_en <= 1;
            end
            3: begin
                if (current_bit != 0) current_bit <= current_bit - 1;
                else begin
                    current_bit <= 39;
                    state <= state + 1; // 4
                end
            end
        endcase
    end

    always_ff @(posedge ready_clk) begin
        case (state)
            1: begin
                qspi_cs <= 0;
            end
        endcase
    end

     // TODO: reset pin
    initial begin
        current_bit = 39;
        qspi_cs = 1;
    end
endmodule

// Delay ~10ms to wait for flash IC to be ready
module vgaplay_qspi_startup_delay (
    input wire clk,
    output wire ready
);
    // Ready when counter wraps around
    logic [12:0] counter = 'b1; // TODO: change back to 19
    assign ready = counter[12];

    always_ff @(negedge clk) begin
        if (!ready) counter <= counter + 1;
    end
endmodule

// // Looping left shift register for sending repeated data over SPI
// module vgaplay_qspi_looping_osr #(
//     parameter SIZE_BITS=8,
//     parameter VALUE='b0
// ) (
//     output wire bit_out,
//     input wire clk
// );
//     logic [SIZE_BITS-1:0] bits = VALUE;
//     assign bit_out = bits[SIZE_BITS-1];

//     always_ff @(posedge clk) begin
//         bits <= {bits[SIZE_BITS-2:0], bits[SIZE_BITS-1]};
//     end
// endmodule