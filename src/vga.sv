/*
 * Copyright (c) 2026 Arca Cengiz
 * SPDX-License-Identifier: Apache-2.0
 */

module vgaplay_vga (
    output logic red, green, blue, vsync, hsync,
    output logic fetch_byte,
    input wire [7:0] pixelbuf,
    input wire vga_clock_mask,
    input wire clk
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

    logic hsync_d;
    logic vsync_d;
    logic rgb_enabled_d;

    always_ff @(posedge clk) begin
        if (vga_clock_mask) begin
            h_counter <= h_counter + 1;

            rgb_enabled_d <= (h_state == 2'b00) && (v_state == 2'b00);
            hsync_d <= h_state != 2'b10;
            vsync_d <= v_state != 2'b10;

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
                H_VISIBLE/2: h_state <= 2'b01;
                (H_VISIBLE + H_FPORCH)/2: h_state <= 2'b10;
                (H_VISIBLE + H_FPORCH + H_SYNC)/2: h_state <= 2'b11;
                H_WHOLE_LINE/2: begin
                    h_state <= 2'b00;
                    h_counter <= 0;
                    v_counter <= v_counter + (v_counter != V_WHOLE_LINE);

                    // Vertical
                    case (v_counter)
                        V_VISIBLE: v_state <= 2'b01;
                        V_VISIBLE + V_FPORCH: v_state <= 2'b10;
                        V_VISIBLE + V_FPORCH + V_SYNC: v_state <= 2'b11;
                        V_WHOLE_LINE: begin
                            v_state <= 2'b00;
                            v_counter <= 0;
                        end
                    endcase
                end
            endcase
        end
	end

    // Ensure output is disabled in porch regions
    wire rgb_enabled;
    assign rgb_enabled = rgb_enabled_d;

    assign hsync = hsync_d;
    assign vsync = vsync_d;

    assign red = fetched_byte[7] && rgb_enabled;
    assign green = fetched_byte[7] && rgb_enabled;
    assign blue = fetched_byte[7] && rgb_enabled;

endmodule