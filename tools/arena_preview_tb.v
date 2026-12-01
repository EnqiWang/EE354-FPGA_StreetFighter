`timescale 1ns/1ps
// Run from assets/ so the real sprite ROMs are loaded. Output goes to .tools/.
module arena_preview_tb;
    parameter CHECK_ONLY = 0;
    parameter ATTACK_PREVIEW_ONLY = 0;
    localparam STRIDE = CHECK_ONLY ? 4 : 1;
    reg clk = 0;
    reg reset = 1;
    reg [9:0] x = 0, y = 0;
    reg video_on = 1;
    wire [11:0] rgb;
    reg [1:0] scene = 0;
    integer xx, yy, fd, sprite_pixels;
    core dut(.clk(clk), .reset(reset), .frame_tick(1'b0),
        .left(1'b0), .right(1'b0), .punch(1'b0), .jump(1'b0), .start(1'b0),
        .pixel_x(x), .pixel_y(y), .video_on(video_on), .rgb(rgb));

    task tick;
        begin #1; clk = 1; #1; clk = 0; #1; end
    endtask

    task render;
        input [1023:0] filename;
        begin
            if (!CHECK_ONLY) begin
                fd = $fopen(filename, "wb");
                if (!fd) begin $display("FAIL: cannot open preview output"); $finish; end
                $fwrite(fd, "P6\n640 480\n255\n");
            end
            sprite_pixels = 0;
            for (yy = 0; yy < 480; yy = yy + STRIDE) begin
                for (xx = 0; xx < 640; xx = xx + STRIDE) begin
                    x = xx; y = yy; tick;
                    if ((^rgb) === 1'bx) begin
                        $display("FAIL: unknown RGB at %d,%d", xx, yy); $finish;
                    end
                    if (dut.player_opaque || dut.enemy_opaque)
                        sprite_pixels = sprite_pixels + 1;
                    if (!CHECK_ONLY)
                        $fwrite(fd, "%c%c%c", {rgb[11:8], rgb[11:8]},
                            {rgb[7:4], rgb[7:4]}, {rgb[3:0], rgb[3:0]});
                end
            end
            if (!CHECK_ONLY) $fclose(fd);
            if (sprite_pixels < 1000 / (STRIDE * STRIDE)) begin
                $display("FAIL: artwork missing (%d visible pixels)", sprite_pixels); $finish;
            end
            $display("Rendered scene %d: %d sprite pixels", scene, sprite_pixels);
        end
    endtask

    initial begin
        tick; tick; reset = 0; tick;
        if (ATTACK_PREVIEW_ONLY) begin
            force dut.state = 1;
            force dut.player_x = 220;
            force dut.enemy_x = 344;
            force dut.player_height = 48;
            force dut.player_frame = 15;
            force dut.enemy_frame = 14;
            render("../.tools/graphics-check/attacks.ppm");
            $display("PASS: both kick poses rendered with the existing ROM dimensions");
            $finish;
        end
        force dut.state = scene;
        render("../.tools/graphics-check/title.ppm");
        scene = 1;
        force dut.player_x = 220;
        force dut.enemy_x = 344;
        force dut.player_hp = 70;
        force dut.enemy_hp = 40;
        force dut.player_frame = 9;
        render("../.tools/graphics-check/play.ppm");
        force dut.player_height = 60;
        force dut.player_frame = 5;
        render("../.tools/graphics-check/jump.ppm");
        force dut.player_height = 0;
        force dut.player_frame = 9;
        // Health, blanking and hit-feedback checks use the actual renderer.
        x = 200; y = 45; tick;
        if (rgb !== 12'h422) begin $display("FAIL: depleted health"); $finish; end
        x = 40; tick;
        if (rgb !== 12'h3CA) begin $display("FAIL: remaining health"); $finish; end
        video_on = 0; tick;
        if (rgb !== 0) begin $display("FAIL: video blanking"); $finish; end
        video_on = 1;
        force dut.player_hurt = 4;
        x = 220; y = 340; tick;
        // Find an opaque sprite pixel and verify the flash color.
        begin : flash_check
            for (xx = 180; xx < 300; xx = xx + 1) begin
                x = xx; tick;
                if (dut.player_opaque) begin
                    if (rgb !== 12'hFCC) begin $display("FAIL: hit flash"); $finish; end
                    disable flash_check;
                end
            end
            $display("FAIL: no sprite pixel for hit flash"); $finish;
        end
        force dut.player_hurt = 0;
        scene = 2;
        force dut.enemy_hp = 0;
        force dut.player_frame = 13;
        force dut.enemy_frame = 12;
        render("../.tools/graphics-check/result.ppm");
        $display("PASS: title, combat, victory, ROM artwork, health, hit flash and blanking");
        $finish;
    end
endmodule
