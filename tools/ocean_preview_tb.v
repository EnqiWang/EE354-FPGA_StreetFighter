`timescale 1ns/1ps
// Small actual-RTL frame sequence for an animated ocean preview.
// Run from assets/. Each frame samples the stage at 1/4 display resolution.
module ocean_preview_tb;
    parameter CROSSOVER_PREVIEW = 0;
    reg clk = 0, reset = 1, frame = 0;
    reg right = 0, jump = 0;
    reg [9:0] x = 0, y = 0;
    wire [11:0] rgb;
    reg [1023:0] filename;
    integer shot, xx, yy, fd, j;
    core dut(.clk(clk), .reset(reset), .frame_tick(frame),
        .left(1'b0), .right(right), .punch(1'b0), .jump(jump), .start(1'b0),
        .pixel_x(x), .pixel_y(y), .video_on(1'b1), .rgb(rgb));
    task tick;
        begin #1; clk = 1; #1; clk = 0; #1; end
    endtask
    initial begin
        tick; reset = 0; tick;
        force dut.state = 1;
        if (CROSSOVER_PREVIEW) begin
            dut.player_x = 240;
            force dut.enemy_x = 300;
            right = 1;
            jump = 1;
        end else begin
            force dut.player_x = 220;
            force dut.enemy_x = 344;
            force dut.player_frame = 0;
        end
        force dut.enemy_frame = 0;
        for (shot = 0; shot < 16; shot = shot + 1) begin
            if (shot != 0)
                for (j = 0; j < (CROSSOVER_PREVIEW ? 3 : 8); j = j + 1) begin
                    frame = 1; tick; frame = 0; tick;
                    if (CROSSOVER_PREVIEW) jump = 0;
                end
            if (CROSSOVER_PREVIEW)
                $sformat(filename, "../.tools/graphics-check/crossover_%02d.ppm", shot);
            else
                $sformat(filename, "../.tools/graphics-check/ocean_%02d.ppm", shot);
            fd = $fopen(filename, "wb");
            if (!fd) begin $display("FAIL: ocean preview output"); $finish; end
            $fwrite(fd, "P6\n160 92\n255\n");
            for (yy = 80; yy < 448; yy = yy + 4)
                for (xx = 0; xx < 640; xx = xx + 4) begin
                    x = xx + 2; y = yy + 2; tick;
                    if ((^rgb) === 1'bx) begin $display("FAIL: unknown ocean pixel"); $finish; end
                    $fwrite(fd, "%c%c%c", {rgb[11:8],rgb[11:8]},
                        {rgb[7:4],rgb[7:4]}, {rgb[3:0],rgb[3:0]});
                end
            $fclose(fd);
        end
        $display("PASS: 16 ocean animation frames rendered from RTL");
        $finish;
    end
endmodule
