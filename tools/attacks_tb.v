`timescale 1ns/1ps
module attacks_tb;
    reg clk = 0, reset = 1, frame = 0;
    reg left = 0, right = 0, punch = 0, jump = 0, start = 0;
    integer i, kick_seen;
    wire [11:0] rgb;
    core dut(.clk(clk), .reset(reset), .frame_tick(frame),
        .left(left), .right(right), .punch(punch), .jump(jump), .start(start),
        .pixel_x(10'd0), .pixel_y(10'd0), .video_on(1'b0), .rgb(rgb));
    task tick;
        begin #5; clk = 1; #5; clk = 0; end
    endtask
    task step;
        begin frame = 1; tick; frame = 0; tick; end
    endtask
    task frames;
        input integer count;
        integer j;
        begin for (j = 0; j < count; j = j + 1) step; end
    endtask
    task tap;
        begin punch = 1; step; punch = 0; tick; end
    endtask
    task new_match;
        begin
            start = 1; step; start = 0; tick;
            if (dut.player_attack !== 0 || dut.player_attack_kind !== 0 ||
                dut.kick_queued !== 0 || dut.combo_window !== 0 ||
                dut.aerial_used !== 0 || dut.player_height !== 0) begin
                $display("FAIL: restart did not clear attack state"); $finish;
            end
            dut.enemy_x = dut.player_x + 60;
            dut.enemy_cooldown = 127;
        end
    endtask
    initial begin
        tick; reset = 0; tick;
        new_match;
        tap; frames(30);
        if (dut.enemy_hp !== 90 || dut.player_attack !== 0) begin
            $display("FAIL: single punch must do 10 damage once"); $finish;
        end

        new_match;
        tap; frames(3); tap;
        if (!dut.kick_queued) begin $display("FAIL: combo not queued"); $finish; end
        kick_seen = 0;
        for (i = 0; i < 45; i = i + 1) begin
            step;
            if (dut.player_frame == 14) kick_seen = kick_seen + 1;
        end
        if (dut.enemy_hp !== 75 || kick_seen == 0 || dut.player_attack !== 0) begin
            $display("FAIL: punch then high kick must do 25 damage once"); $finish;
        end

        new_match;
        tap; frames(13); tap; frames(30);
        if (dut.enemy_hp !== 90 || dut.kick_queued !== 0) begin
            $display("FAIL: late second tap must not queue a kick"); $finish;
        end

        new_match;
        // 90-pixel separation is outside punch range but inside kick range.
        force dut.enemy_x = 210;
        tap; frames(3); tap; frames(45);
        if (dut.enemy_hp !== 85) begin $display("FAIL: distinct high-kick range"); $finish; end
        release dut.enemy_x;

        new_match;
        dut.enemy_hp = 24;
        tap; frames(3); tap; frames(45);
        if (dut.enemy_hp !== 0 || dut.state !== 2) begin
            $display("FAIL: high kick knockout must saturate health at zero"); $finish;
        end

        new_match;
        dut.enemy_x = dut.player_x + 200;
        tap; frames(3); tap; frames(45);
        if (dut.enemy_hp !== 100) begin $display("FAIL: out-of-range combo hit"); $finish; end

        new_match;
        jump = 1; step; jump = 0; tick;
        // Attack early on the rising arc, before going above the CPU's head.
        dut.enemy_x = dut.player_x + 90;
        tap;
        if (dut.player_attack_kind !== 2 || !dut.aerial_used) begin
            $display("FAIL: airborne tap must start a flying kick"); $finish;
        end
        right = 1; step; right = 0; tick;
        if (dut.player_x !== 124) begin $display("FAIL: flying-kick air steering"); $finish; end
        tap;
        if (dut.player_attack >= 18) begin $display("FAIL: second aerial attack restarted"); $finish; end
        frames(40);
        if (dut.enemy_hp !== 82 || dut.player_height !== 0 || dut.player_attack !== 0) begin
            $display("FAIL: flying kick damage, landing or one-hit limit"); $finish;
        end

        new_match;
        jump = 1; punch = 1; step; jump = 0; punch = 0; tick;
        frames(18);
        if (dut.player_attack !== 0 || dut.player_height == 0) begin
            $display("FAIL: simultaneous jump/attack or aerial recovery"); $finish;
        end
        tap;
        if (dut.player_attack !== 0) begin
            $display("FAIL: recovered air attack repeated before landing"); $finish;
        end
        frames(10);
        if (dut.enemy_hp !== 82) begin $display("FAIL: aerial repeat damage"); $finish; end

        new_match;
        // A fresh takeoff can attack immediately after the preceding landing.
        dut.player_height = 1;
        dut.jump_velocity = -1;
        dut.aerial_used = 1;
        step;
        jump = 1; punch = 1; step; jump = 0; punch = 0; tick;
        if (dut.player_height !== 17 || dut.player_attack_kind !== 2 ||
            dut.player_attack !== 18) begin
            $display("FAIL: new jump did not renew aerial attack"); $finish;
        end

        new_match;
        // An aerial move that lands before its impact tick must miss.
        dut.player_height = 12;
        dut.jump_velocity = -11;
        tap; frames(20);
        if (dut.enemy_hp !== 100 || dut.player_attack !== 0) begin
            $display("FAIL: aerial kick remained active after landing"); $finish;
        end

        new_match;
        dut.enemy_hp = 10;
        jump = 1; step; jump = 0; tick;
        tap; frames(20);
        if (dut.enemy_hp !== 0 || dut.state !== 2) begin
            $display("FAIL: flying kick knockout must saturate health at zero"); $finish;
        end
        new_match;
        tap; tap;
        if (!dut.kick_queued) begin $display("FAIL: reset test setup"); $finish; end
        new_match;
        $display("PASS: punch, combo timing, kick sprites, damage, misses, air steering, landing, aerial limit, KO and restart");
        $finish;
    end
endmodule
