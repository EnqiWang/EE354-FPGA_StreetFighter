`timescale 1ns/1ps
module background_tb;
    reg clk = 0, reset = 1, frame = 0, start = 0, video_on = 1;
    reg [1:0] scene = 0;
    reg [9:0] x = 0, y = 0;
    wire [11:0] rgb;
    integer i;
    integer phase_index, column, count_near, count_far;
    reg [7:0] test_phase = 0;
    reg [127:0] near_mask, far_mask, previous_near, previous_far;
    core dut(.clk(clk), .reset(reset), .frame_tick(frame),
        .left(1'b0), .right(1'b0), .punch(1'b0), .jump(1'b0), .start(start),
        .pixel_x(x), .pixel_y(y), .video_on(video_on), .rgb(rgb));
    task tick;
        begin #5; clk = 1; #5; clk = 0; end
    endtask
    task step;
        begin frame = 1; tick; frame = 0; tick; end
    endtask
    task pixel;
        input [9:0] px, py;
        input [11:0] expected;
        begin
            x = px; y = py; tick;
            if (rgb !== expected) begin
                $display("FAIL: pixel %d,%d got %h expected %h", px,py,rgb,expected); $finish;
            end
        end
    endtask
    initial begin
        force dut.state = scene;
        force dut.player_x = 900;
        force dut.enemy_x = 1000;
        tick; reset = 0; tick;
        for (i = 0; i < 20; i = i + 1) tick;
        if (dut.ocean_phase !== 0 || dut.cloud_offset !== 0 || dut.cloud_slow_offset !== 0) begin
            $display("FAIL: scenery moved without a video-frame tick"); $finish;
        end
        // A playing scene exposes all cloud pixels without the title card.
        scene = 1;
        pixel(40,140,12'hFFF);
        pixel(374,196,12'hFFF);
        pixel(16,266,12'h49A);
        pixel(0,382,12'hCEF);
        pixel(300,430,12'hEC9);
        pixel(40,45,12'h3CA);
        for (i = 0; i < 120; i = i + 1) step;
        if (dut.ocean_phase !== 120 || dut.cloud_offset !== 30 || dut.cloud_slow_offset !== 15) begin
            $display("FAIL: scenery speed dividers"); $finish;
        end
        pixel(40,140,12'h59E);
        pixel(374,196,12'h8CF);
        pixel(16,266,12'h278);
        pixel(0,382,12'h9DD);
        // Animation must leave dry sand, HUD and video blanking stable.
        pixel(300,430,12'hEC9);
        pixel(40,45,12'h3CA);
        video_on = 0; pixel(72,266,12'h000); video_on = 1;
        scene = 0; step;
        scene = 2; step;
        start = 1; step; start = 0;
        if (dut.ocean_phase !== 123) begin
            $display("FAIL: scenery froze on title/result or reset on restart"); $finish;
        end
        dut.ocean_phase = 255;
        dut.cloud_offset = 639;
        dut.cloud_slow_offset = 639;
        step;
        if (dut.ocean_phase !== 0 || dut.cloud_offset !== 0 || dut.cloud_slow_offset !== 0) begin
            $display("FAIL: phase or cloud wrapping"); $finish;
        end
        reset = 1; tick;
        if (dut.ocean_phase !== 0 || dut.cloud_offset !== 0 || dut.cloud_slow_offset !== 0) begin
            $display("FAIL: scenery reset"); $finish;
        end
        reset = 0;
        scene = 1;
        // Every phase, including wrap: each strip keeps its length and moves
        // by exactly one horizontal pixel every two frames. It never blinks.
        force dut.ocean_phase = test_phase;
        for (phase_index = 0; phase_index <= 256; phase_index = phase_index + 1) begin
            test_phase = phase_index;
            count_near = 0; count_far = 0;
            for (column = 0; column < 128; column = column + 1) begin
                x = column; y = 266; tick;
                near_mask[column] = (rgb == 12'h49A);
                if (near_mask[column]) count_near = count_near + 1;
                y = 279; tick;
                far_mask[column] = (rgb == 12'h49A);
                if (far_mask[column]) count_far = count_far + 1;
            end
            if (count_near != 28 || count_far != 42) begin
                $display("FAIL: ripple disappeared or changed length at phase %d", phase_index); $finish;
            end
            if (phase_index != 0) begin
                if (phase_index % 2 == 0) begin
                    if (near_mask !== {previous_near[0], previous_near[127:1]} ||
                        far_mask !== {previous_far[126:0], previous_far[127]}) begin
                        $display("FAIL: ripple did not translate smoothly at phase %d", phase_index); $finish;
                    end
                end else if (near_mask !== previous_near || far_mask !== previous_far) begin
                    $display("FAIL: ripple flickered between movement steps"); $finish;
                end
            end
            previous_near = near_mask; previous_far = far_mask;
        end
        release dut.ocean_phase;
        $display("PASS: frame-only animation, cloud drift, water motion, surf, wrapping, title/result, restart, HUD and blanking");
        $finish;
    end
endmodule
