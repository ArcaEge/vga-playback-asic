/*
 * Copyright (c) 2026 Arca Cengiz
 * SPDX-License-Identifier: Apache-2.0
 */

module vgaplay_qspi (
    output logic [3:0] qspi_io_out,
    input wire [3:0] qspi_io_in,
    output logic [3:0] qspi_oe,
    output logic qspi_cs,
    output logic qspi_clk,
    output logic vga_clock_mask,
    output wire [7:0] pixelbuf,
    input wire fetch_byte,
    input wire [26:0] address,
    output logic [26:0] current_address,
    input wire address_jump,
    input wire phase,
    input wire clk,
    input wire rst_n
);
    typedef enum logic [4:0] {
        S_BEGIN, S_STARTUP_DELAY,
        S_WAKE_START, S_WAKE_TRANSMIT, S_WAKE_DELAY,
        S_READ_START, S_READ_TRANSMIT, S_READ_DUMMY,
        S_READ_PHASE_ALIGN,
        S_READ_PREFETCH_1_MSB, S_READ_PREFETCH_1_LSB,
        S_READ_PREFETCH_2_MSB, S_READ_PREFETCH_2_LSB,
        S_READ_RECEIVE_MSB, S_READ_RECEIVE_LSB,
        S_READ_JUMP_DELAY
    } state_t;

    state_t state = S_BEGIN;
    logic [19:0] counter = 'b0;
    
    logic qspi_clk_en = 0;

    logic [7:0] pixelbuf_current;
    logic [7:0] pixelbuf_next;
    assign pixelbuf = pixelbuf_current;

    wire [7:0] wake_bits;
    wire [39:0] read_bits;
    assign wake_bits = 8'hAB;
    assign read_bits = {8'h6C, 5'b0, address};

    assign qspi_clk = qspi_clk_en & ~clk;

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            qspi_clk_en <= 0;
            counter <= 'b0;
            state <= S_BEGIN;
            pixelbuf_next <= 0;
            pixelbuf_current <= 0;
            vga_clock_mask <= 0;
            qspi_cs <= 1;
        end

        else case (state)
            S_BEGIN: begin
                state <= S_STARTUP_DELAY;
                counter <= 2**19-1;
                qspi_cs <= 1;
                qspi_oe <= 4'b0;
                qspi_clk_en <= 0;
                vga_clock_mask <= 0;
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
                    qspi_io_out <= {3'b110, wake_bits[7]};
                end
            end
            S_WAKE_TRANSMIT: begin
                if (counter != 0) begin
                    counter <= counter - 1;
                    qspi_io_out <= {3'b110, wake_bits[counter[2:0] - 1]};
                end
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
                    qspi_io_out <= {3'b110, read_bits[39]};
                end
            end
            S_READ_TRANSMIT: begin
                if (counter != 0) begin
                    counter <= counter - 1;
                    qspi_io_out <= {3'b110, read_bits[counter[5:0] - 1]};
                end
                else begin
                    current_address <= address;
                    state <= S_READ_DUMMY;
                    counter <= 7;
                    qspi_oe <= 4'b0;
                end
            end
            S_READ_DUMMY: begin
                if (counter != 0) counter <= counter - 1;
                else begin
                    state <= S_READ_PHASE_ALIGN;
                    qspi_clk_en <= 0;
                end
            end
            S_READ_PHASE_ALIGN: begin
                if (!phase) begin
                    state <= S_READ_PREFETCH_1_MSB;
                    qspi_clk_en <= 1;
                end
            end
            S_READ_PREFETCH_1_MSB: begin
                // phase == 1
                state <= S_READ_PREFETCH_1_LSB;
                pixelbuf_current[7:4] <= qspi_io_in;
            end
            S_READ_PREFETCH_1_LSB: begin
                // phase == 0
                state <= S_READ_PREFETCH_2_MSB;
                pixelbuf_current[3:0] <= qspi_io_in;
            end
            S_READ_PREFETCH_2_MSB: begin
                // phase == 1
                state <= S_READ_PREFETCH_2_LSB;
                pixelbuf_next[7:4] <= qspi_io_in;
            end
            S_READ_PREFETCH_2_LSB: begin
                // phase == 0
                state <= S_READ_RECEIVE_MSB;
                qspi_clk_en <= fetch_byte;
                pixelbuf_next[3:0] <= qspi_io_in;
            end
            S_READ_RECEIVE_MSB: begin
                // phase == 1
                state <= S_READ_RECEIVE_LSB;
                if (qspi_clk_en) pixelbuf_next[7:4] <= qspi_io_in;
            end
            S_READ_RECEIVE_LSB: begin
                // phase == 0
                vga_clock_mask <= 1;
                if (qspi_clk_en) begin
                    if (fetch_byte) pixelbuf_current <= {pixelbuf_next[7:4], qspi_io_in};
                    else pixelbuf_next[3:0] <= qspi_io_in;
                end
                else if (fetch_byte) pixelbuf_current <= pixelbuf_next;

                if (fetch_byte) current_address <= current_address + 1;
                qspi_clk_en <= fetch_byte;

                if (address_jump) begin
                    state <= S_READ_JUMP_DELAY;
                    qspi_cs <= 1;
                    qspi_oe <= 4'b0;
                    qspi_clk_en <= 0;
                    counter <= 4;
                end
                else state <= S_READ_RECEIVE_MSB;
            end
            S_READ_JUMP_DELAY: begin
                if (counter != 0) counter <= counter - 1;
                else begin
                    state <= S_READ_START;
                    current_address <= address;
                    counter <= 1;
                    qspi_cs <= 0;
                end
            end
            default;
        endcase
    end
endmodule