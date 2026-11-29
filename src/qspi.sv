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
    assign qspi_io_out = {3'b110, out_bits[current_bit]};

    logic [2:0] dummy;

    assign qspi_clk = qspi_clk_en & clk;

    always_ff @(negedge ready_clk) begin
        case (state)
            0: begin
                // Switching to state 1
                state <= state + 1;
                qspi_oe <= 4'b1111;
            end
            1: begin
                // Switching to state 2
                state <= state + 1;
            end
            2: begin
                // Switching to state 3
                state <= state + 1;
                qspi_oe <= 4'b1111;
                qspi_clk_en <= 1;
                current_bit <= 39;
            end
            3: begin
                if (current_bit != 0) current_bit <= current_bit - 1;
                else begin
                    // Switching to state 4
                    state <= state + 1;
                    dummy <= 7;
                    qspi_oe <= 0;
                end
            end
            4: begin
                if (dummy != 0) dummy <= dummy - 1;
                else begin
                    // Switching to state 5
                    state <= state + 1;
                    // qspi_clk_en <= 0;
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
