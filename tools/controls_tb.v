`timescale 1ns/1ps
// Exercises physical button mapping, debounce, frame-event capture and combat.
module controls_tb;
    reg clk = 0;
    reg left = 0, right = 0, center = 0, up = 0, down = 0, reset = 1;
    reg frame = 0;
    integer i, highest;
    top #(.DEBOUNCE_CYCLES(4)) dut(
        .CLK100MHZ(clk), .BTNL(left), .BTNR(right), .BTNC(center),
        .BTNU(up), .BTND(down), .SW0(reset),
        .VGA_HS(), .VGA_VS(), .VGA_R(), .VGA_G(), .VGA_B());
    task tick;
        begin #5; clk = 1; #5; clk = 0; end
    endtask
    task settle;
        integer j;
        begin for (j = 0; j < 14; j = j + 1) tick; end
    endtask
    task game_frame;
        begin frame = 1; tick; frame = 0; tick; end
    endtask
    task down_press;
        begin down = 1; settle; game_frame; down = 0; settle; end
    endtask
    initial begin
        force dut.frame_tick = frame;
        for (i = 0; i < 270; i = i + 1) tick;
        reset = 0; settle;
        if (dut.game.state !== 0) begin $display("FAIL: initial title"); $finish; end
        up = 1; settle; game_frame;
        if (dut.game.state !== 0 || dut.game.player_height !== 0) begin
            $display("FAIL: Up must not start the game"); $finish;
        end
        up = 0; settle;
        center = 1; settle; game_frame; center = 0; settle;
        if (dut.game.state !== 0) begin $display("FAIL: Center must not start"); $finish; end
        down_press;
        if (dut.game.state !== 1 || dut.game.player_attack !== 0) begin
            $display("FAIL: Down must start without punching"); $finish;
        end
        right = 1; settle; game_frame; right = 0; settle;
        if (dut.game.player_x !== 124) begin $display("FAIL: Right movement"); $finish; end
        left = 1; settle; game_frame; left = 0; settle;
        if (dut.game.player_x !== 120) begin $display("FAIL: Left movement"); $finish; end

        up = 1; settle; game_frame;
        if (dut.game.player_height !== 17) begin $display("FAIL: Up jump"); $finish; end
        highest = 17;
        for (i = 0; i < 40; i = i + 1) begin
            game_frame;
            if (dut.game.player_height > highest) highest = dut.game.player_height;
            if (dut.game.player_height > 153) begin $display("FAIL: jump bounds"); $finish; end
        end
        if (highest != 153 || dut.game.player_height !== 0) begin
            $display("FAIL: jump apex or landing"); $finish;
        end
        // Holding Up must not repeatedly jump after landing.
        game_frame;
        if (dut.game.player_height !== 0) begin $display("FAIL: held Up repeated"); $finish; end
        up = 0; settle;
        center = 1; settle; game_frame;
        if (dut.game.player_attack !== 20) begin $display("FAIL: Center punch"); $finish; end
        center = 0; settle;

        dut.game.enemy_x = dut.game.player_x + 60;
        dut.game.enemy_attack = 12;
        game_frame;
        if (dut.game.player_hp !== 90) begin $display("FAIL: grounded damage"); $finish; end
        down_press;
        if (dut.game.player_hp !== 100 || dut.game.enemy_hp !== 100 ||
            dut.game.player_x !== 120 || dut.game.enemy_x !== 480 ||
            dut.game.player_attack !== 0 || dut.game.player_height !== 0) begin
            $display("FAIL: Down restart during play"); $finish;
        end
        up = 1; settle; game_frame; up = 0; settle;
        game_frame; game_frame; game_frame;
        dut.game.enemy_x = dut.game.player_x + 60;
        dut.game.enemy_attack = 12;
        game_frame;
        if (dut.game.player_hp !== 100) begin $display("FAIL: jump evasion"); $finish; end
        down_press;
        dut.game.enemy_x = dut.game.player_x + 60;
        dut.game.enemy_hp = 10;
        dut.game.player_attack = 12;
        game_frame;
        if (dut.game.state !== 2) begin $display("FAIL: knockout"); $finish; end
        down_press;
        if (dut.game.state !== 1 || dut.game.enemy_hp !== 100) begin
            $display("FAIL: Down restart after knockout"); $finish;
        end
        $display("PASS: physical controls, start, movement, jump, landing, punch, evasion and restart");
        $finish;
    end
endmodule
