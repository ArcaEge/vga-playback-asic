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
    // // Startup delay
    // wire ready;
    // wire ready_clk;
    // assign ready_clk = clk & ready;
    // vgaplay_qspi_startup_delay delay (.clk, .ready);

    typedef enum logic [4:0] {
        S_BEGIN, S_STARTUP_DELAY,
        S_WAKE_START, S_WAKE_TRANSMIT, S_WAKE_DELAY,
        S_READ_START, S_READ_TRANSMIT, S_READ_DUMMY
    } state_t;

    // 0 = idle, 1 = start (1), 2 = start (2), 3 = transmit, 4 = dummy, 5 = receive, 6 = end, 7 = idle (end)
    state_t state = S_BEGIN;
    logic [19:0] counter = 'b0;
    
    logic qspi_clk_en = 0;

    wire [7:0] wake_bits;
    wire [39:0] read_bits;
    assign wake_bits = 8'hAB;
    assign read_bits = {8'h13, 32'h67A0}; // 'h6C

    assign qspi_io_out = {3'b110,
            state == S_WAKE_TRANSMIT ? wake_bits[counter[2:0]] : (
            state == S_READ_TRANSMIT ? read_bits[counter[5:0]] : 'x
        )};

    assign qspi_clk = qspi_clk_en & clk;

    always_ff @(posedge clk) begin
        // case (state)
        //     S_BEGIN: begin
                
        //     end
        // endcase
    end

    always_ff @(negedge clk) begin
        case (state)
            S_BEGIN: begin
                state <= S_STARTUP_DELAY;
                counter <= 2**12-1; // TODO: change back to 19
                qspi_cs <= 1;
                qspi_oe <= 4'b0;
                qspi_clk_en <= 0;
            end
            S_STARTUP_DELAY: begin
                if (counter != 0) counter <= counter - 1;
                else begin
                    state <= S_WAKE_START;
                    counter <= 1;
                    qspi_cs <= 0;
                end
            end
            S_WAKE_START: begin
                if (counter != 0) counter <= counter - 1;
                else begin
                    state <= S_WAKE_TRANSMIT;
                    counter <= 7;
                    qspi_oe <= 4'b1101;
                    qspi_clk_en <= 1;
                end
            end
            S_WAKE_TRANSMIT: begin
                if (counter != 0) counter <= counter - 1;
                else begin
                    state <= S_WAKE_DELAY;
                    counter <= 2**12-1;
                    qspi_oe <= 4'b0;
                    qspi_clk_en <= 0;
                    qspi_cs <= 1;
                end
            end
            S_WAKE_DELAY: begin
                if (counter != 0) counter <= counter - 1;
                else begin
                    state <= S_READ_START;
                    counter <= 1;
                    qspi_cs <= 0;
                end
            end
            S_READ_START: begin
                if (counter != 0) counter <= counter - 1;
                else begin
                    state <= S_READ_TRANSMIT;
                    counter <= 39;
                    qspi_oe <= 4'b1101;
                    qspi_clk_en <= 1;
                end
            end
            S_READ_TRANSMIT: begin
                if (counter != 0) counter <= counter - 1;
                else begin
                    state <= S_READ_DUMMY;
                    counter <= 7;
                    qspi_oe <= 4'b0;
                end
            end
        endcase
    end

     // TODO: reset pin
endmodule

// // Delay ~10ms to wait for flash IC to be ready
// module vgaplay_qspi_startup_delay (
//     input wire clk,
//     output wire ready
// );
//     // Ready when counter wraps around
//     logic [12:0] counter = 'b1; // TODO: change back to 19
//     assign ready = counter[12];

//     always_ff @(negedge clk) begin
//         if (!ready) counter <= counter + 1;
//     end
// endmodule
