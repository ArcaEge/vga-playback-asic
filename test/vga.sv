`default_nettype none
`timescale 1ns / 1ps

// Testbench VGA monitor: checks sync timing and saves each frame as a PPM image.
// One pixel per clk. Lines are taken to start at the first visible pixel
// (visible, front porch, sync, back porch), which is how vgaplay_vga counts.
//
// Python can read: errors, frames_done, x_pixels
// Images: <PREFIX>_000.ppm, <PREFIX>_001.ppm, ... (plain PPM, 1 bit per colour)
module vga_monitor #(
    parameter integer H_VISIBLE = 640,
    parameter integer H_FPORCH  = 16,
    parameter integer H_SYNC    = 96,
    parameter integer H_BPORCH  = 48,
    parameter integer V_VISIBLE = 480,
    parameter integer V_FPORCH  = 10,
    parameter integer V_SYNC    = 2,
    parameter integer V_BPORCH  = 33,
    parameter         PREFIX     = "frame"
) (
    input wire clk,
    input wire hsync,
    input wire vsync,
    input wire red,
    input wire green,
    input wire blue
);
    localparam integer H_TOTAL = H_VISIBLE + H_FPORCH + H_SYNC + H_BPORCH;
    localparam integer V_TOTAL = V_VISIBLE + V_FPORCH + V_SYNC + V_BPORCH;
    localparam integer X_START = H_SYNC + H_BPORCH;
    localparam integer Y_START = V_SYNC + V_BPORCH;

    integer errors      = 0;
    integer frames_done = 0;
    integer x_pixels    = 0;    // visible pixels that were X/Z

    integer t         = 0;      // clock counter
    integer x         = -1;     // clocks since last hsync fall (-1 = not synced yet)
    integer n         = -1;     // hsync falls since last vsync fall (-1 = not synced yet)
    integer hs_fall_t = -1, vs_fall_t = -1;
    integer row, col;
    integer fd        = 0;
    integer frame_idx = 0;
    reg     hs_d = 1'b1, vs_d = 1'b1;
    reg     visible;
    reg [8*64-1:0] fname;

    task err(input [8*80-1:0] msg);
        begin
            $display("%t ERROR: %0s", $time, msg);
            errors = errors + 1;
        end
    endtask

    always @(posedge clk) begin
        // ---- vsync edges ----
        if (vs_d === 1'b1 && vsync === 1'b0) begin
            if (vs_fall_t >= 0 && t - vs_fall_t != H_TOTAL * V_TOTAL) begin
                $display("%t ERROR: vga frame length %0d clocks, expected %0d",
                         $time, t - vs_fall_t, H_TOTAL * V_TOTAL);
                errors = errors + 1;
            end
            vs_fall_t = t;
            n = 0;
            // start a new image file
            if (fd != 0) begin
                $fclose(fd);
                fd = 0;
                err("frame ended before all visible rows were seen");
            end
            $sformat(fname, "frames/%0s_%0d.ppm", PREFIX, frame_idx);
            fd = $fopen(fname, "w");
            $fwrite(fd, "P3\n%0d %0d\n1\n", H_VISIBLE, V_VISIBLE);
            frame_idx = frame_idx + 1;
        end
        if (vs_d === 1'b0 && vsync === 1'b1 && vs_fall_t >= 0 &&
            t - vs_fall_t != H_TOTAL * V_SYNC) begin
            $display("%t ERROR: vsync low for %0d clocks, expected %0d",
                     $time, t - vs_fall_t, H_TOTAL * V_SYNC);
            errors = errors + 1;
        end

        // ---- hsync edges ----
        if (hs_d === 1'b1 && hsync === 1'b0) begin
            if (hs_fall_t >= 0 && t - hs_fall_t != H_TOTAL) begin
                $display("%t ERROR: line length %0d clocks, expected %0d",
                         $time, t - hs_fall_t, H_TOTAL);
                errors = errors + 1;
            end
            hs_fall_t = t;
            x = 0;
            if (n >= 0) n = n + 1;
        end else if (x >= 0) begin
            x = x + 1;
        end
        if (hs_d === 1'b0 && hsync === 1'b1 && hs_fall_t >= 0 && t - hs_fall_t != H_SYNC) begin
            $display("%t ERROR: hsync low for %0d clocks, expected %0d",
                     $time, t - hs_fall_t, H_SYNC);
            errors = errors + 1;
        end

        // ---- pixels ----
        row = n - Y_START;
        col = x - X_START;
        visible = (n >= 0) && (x >= 0) &&
                  (row >= 0) && (row < V_VISIBLE) && (col >= 0) && (col < H_VISIBLE);

        if (visible) begin
            if (^{red, green, blue} === 1'bx) x_pixels = x_pixels + 1;
            if (fd != 0) begin
                $fwrite(fd, "%0d %0d %0d ", red === 1'b1, green === 1'b1, blue === 1'b1);
                if (col == H_VISIBLE - 1) $fwrite(fd, "\n");
                if (col == H_VISIBLE - 1 && row == V_VISIBLE - 1) begin
                    $fclose(fd);
                    fd = 0;
                    frames_done = frames_done + 1;
                end
            end
        end else if (n >= 0 && x >= 0 && (red === 1'b1 || green === 1'b1 || blue === 1'b1)) begin
            $display("%t ERROR: RGB active during blanking (row %0d, col %0d)", $time, row, col);
            errors = errors + 1;
        end

        hs_d = hsync;
        vs_d = vsync;
        t = t + 1;
    end
endmodule