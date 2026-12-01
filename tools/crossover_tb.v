`timescale 1ns/1ps
module crossover_tb;
    reg clk = 0, reset = 1, frame = 0;
    reg left = 0, right = 0, punch = 0, jump = 0, start = 0;
    reg [9:0] px = 0;
    wire [11:0] rgb;
    integer i, peak;
    core dut(.clk(clk), .reset(reset), .frame_tick(frame),
        .left(left), .right(right), .punch(punch), .jump(jump), .start(start),
        .pixel_x(px), .pixel_y(10'd320), .video_on(1'b1), .rgb(rgb));
    task tick;
        begin #5; clk = 1; #5; clk = 0; end
    endtask
    task step;
        begin frame = 1; tick; frame = 0; tick; end
    endtask
    initial begin
        tick; reset = 0; tick;
        start = 1; step; start = 0; tick;
        dut.player_x = 240;
        force dut.enemy_x = 300;
        dut.enemy_cooldown = 127;
        // Walking alone must stop at body contact.
        right = 1;
        for (i = 0; i < 20; i = i + 1) step;
        if (dut.player_x !== 268) begin $display("FAIL: grounded body collision"); $finish; end
        jump = 1; step; jump = 0;
        peak = 17;
        for (i = 0; i < 40; i = i + 1) begin
            step;
            if (dut.player_height > peak) peak = dut.player_height;
        end
        right = 0;
        if (dut.player_x <= 332 || dut.player_height !== 0 || peak != 153) begin
            $display("FAIL: jump did not clear and land beyond the CPU"); $finish;
        end
        if (!dut.player_face_left || dut.enemy_face_left || dut.distance_x > 200) begin
            $display("FAIL: facing or absolute distance after crossover"); $finish;
        end
        px = dut.player_x + 40; tick;
        if (dut.sprites.player_col !== (6'd63 - dut.sprites.player_dx[6:1])) begin
            $display("FAIL: player artwork not mirrored after crossover"); $finish;
        end
        px = 340; tick;
        if (dut.sprites.enemy_col !== dut.sprites.enemy_dx[6:1]) begin
            $display("FAIL: CPU artwork not mirrored after crossover"); $finish;
        end
        // Walk back toward the CPU: grounded contact must also work from the right.
        left = 1;
        for (i = 0; i < 30; i = i + 1) step;
        left = 0;
        if (dut.player_x !== 332) begin $display("FAIL: body collision from the right"); $finish; end
        punch = 1; step; punch = 0;
        for (i = 0; i < 22; i = i + 1) step;
        if (dut.enemy_hp !== 90) begin $display("FAIL: left-facing punch missed"); $finish; end
        // Jump back across in the other direction.
        left = 1; jump = 1; step; jump = 0;
        for (i = 0; i < 40; i = i + 1) step;
        left = 0;
        if (dut.player_x >= 268 || dut.player_height !== 0 || dut.player_face_left) begin
            $display("FAIL: reverse crossover"); $finish;
        end
        release dut.enemy_x;
        // CPU must approach a player on its right and hit at close range.
        dut.player_x = 400; dut.enemy_x = 300; step;
        if (dut.enemy_x !== 301) begin $display("FAIL: CPU cannot follow right"); $finish; end
        dut.enemy_x = 340; dut.enemy_attack = 12; step;
        if (dut.player_hp !== 90) begin $display("FAIL: right-facing CPU attack"); $finish; end
        // Both screen edges remain solid while airborne.
        dut.player_x = 584; dut.player_height = 100;
        right = 1; step; right = 0;
        if (dut.player_x !== 584) begin $display("FAIL: right stage edge"); $finish; end
        dut.player_x = 24; dut.player_height = 100;
        left = 1; step; left = 0;
        if (dut.player_x !== 24) begin $display("FAIL: left stage edge"); $finish; end
        $display("PASS: grounded collision, jumping over CPU both ways, landing, mirrored sprites, side-aware hits, CPU pursuit and edges");
        $finish;
    end
endmodule
