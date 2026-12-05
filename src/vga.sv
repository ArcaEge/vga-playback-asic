/*
 * Copyright (c) 2026 Arca Cengiz
 * SPDX-License-Identifier: Apache-2.0
 */

module vgaplay_vga (
    output logic red, green, blue, vsync, hsync,
    output logic fetch_byte,
    input wire [7:0] pixelbuf,
    input wire vga_clock_mask,
    input wire [26:0] current_address,
    output wire [26:0] address,
    output logic address_jump,
    input wire phase,
    input wire play,
    input wire clk,
    input wire rst_n
);
    // Horizontal timings
    localparam  H_VISIBLE = 638,
                H_FPORCH = 16,
                H_SYNC = 96,
                H_BPORCH = 48,
                H_WHOLE_LINE = H_VISIBLE + H_FPORCH + H_SYNC + H_BPORCH;

    // Vertical timings
    localparam  V_VISIBLE = 479,
                V_FPORCH = 10,
                V_SYNC = 2,
                V_BPORCH = 33,
                V_WHOLE_LINE = V_VISIBLE + V_FPORCH + V_SYNC + V_BPORCH;

    // Pixel counters + state
    // 00 = visible, 01 = front porch, 10 = sync, 11 = back porch
    logic [9:0] h_counter,
                v_counter;
    logic [1:0] h_state,
                v_state;
    
    logic [7:0] fetched_byte;
    logic [26:0] last_h_address;
    logic [26:0] last_frame_address;
    logic frame_repeat;
    assign address = !frame_repeat && v_state != 2'b00 ? last_frame_address : last_h_address;

    logic [7:0] last_h_run;
    logic [7:0] last_frame_run;

    // Ensure output is disabled in porch regions
    logic rgb_enabled;

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            fetched_byte <= 0;
            last_h_address <= 0;
            last_frame_address <= 0;
            frame_repeat <= 0;
            h_counter <= 0;
            v_counter <= 0;
            h_state <= 0;
            v_state <= 0;
            last_h_run <= 0;
            last_frame_run <= 0;
            fetch_byte <= 0;
            address_jump <= 1;
        end
        else if (vga_clock_mask && phase) begin
            h_counter <= h_counter + 1;

            rgb_enabled <= (h_state == 2'b00) && (v_state == 2'b00);
            hsync <= h_state != 2'b10;
            vsync <= v_state != 2'b10;

            // First pixel on even line
            if (h_counter == 0 && v_counter[0] == 0 && v_state == 2'b00) last_h_run <= fetched_byte;

            if (h_state == 2'b01) address_jump <= 0;

            if (h_state == 2'b00 && v_state == 2'b00) begin
                if (fetched_byte[6:0] == 0) begin
                    fetched_byte <= pixelbuf;
                    fetch_byte <= 1;
                end
                else begin
                    fetched_byte[6:0] <= fetched_byte[6:0] - 1;
                    fetch_byte <= 0;
                end
            end
            else fetch_byte <= 0;

            // Horizontal
            case (h_counter)
                H_VISIBLE/2: begin
                    h_state <= 2'b01;
                    
                    if (v_counter[0] == 0) address_jump <= 1;
                end
                (H_VISIBLE + H_FPORCH)/2: h_state <= 2'b10;
                (H_VISIBLE + H_FPORCH + H_SYNC)/2: h_state <= 2'b11;
                H_WHOLE_LINE/2: begin
                    h_state <= 2'b00;
                    h_counter <= 0;
                    last_h_address <= current_address;
                    v_counter <= v_counter + (v_counter != V_WHOLE_LINE);

                    // Wrapping from even to repeat
                    if (v_counter[0] == 0 && v_state == 2'b00) fetched_byte <= last_h_run;

                    // Vertical
                    case (v_counter)
                        V_VISIBLE: v_state <= 2'b01;
                        V_VISIBLE + V_FPORCH: v_state <= 2'b10;
                        V_VISIBLE + V_FPORCH + V_SYNC: v_state <= 2'b11;
                        V_WHOLE_LINE: begin
                            v_state <= 2'b00;
                            v_counter <= 0;

                            frame_repeat <= play ? ~frame_repeat : 1'b0;

                            if (frame_repeat) begin
                                last_frame_address <= current_address;
                                last_frame_run <= fetched_byte;
                            end
                            else fetched_byte <= last_frame_run;
                        end
                    endcase
                end
            endcase
        end
	end

    assign red = fetched_byte[7] && rgb_enabled;
    assign green = fetched_byte[7] && rgb_enabled;
    assign blue = fetched_byte[7] && rgb_enabled;
endmodule