// code for the core module of the Street Fighter game
module core(
    input wire clk,
    input wire reset,
    input wire frame_tick,

    input wire left,
    input wire right,
    input wire punch,
    input wire jump,
    input wire start,

    input wire [9:0] pixel_x,
    input wire [9:0] pixel_y,
    input wire video_on,

    output wire [11:0] rgb
);

    localparam TITLE  = 2'd0;
    localparam PLAY   = 2'd1;
    localparam RESULT = 2'd2;
    localparam ATTACK_PUNCH = 2'd0;
    localparam ATTACK_KICK  = 2'd1;
    localparam ATTACK_AIR   = 2'd2;

    // Scenery keeps moving on the title/result screens and across restarts.
    // All offsets change only in vertical blanking, once per video frame.
    reg [7:0] ocean_phase;
    reg [9:0] cloud_offset, cloud_slow_offset;
    always @(posedge clk) begin
        if (reset) begin
            ocean_phase <= 0;
            cloud_offset <= 0;
            cloud_slow_offset <= 0;
        end else if (frame_tick) begin
            ocean_phase <= ocean_phase + 1'b1;
            if (ocean_phase[1:0] == 3)
                cloud_offset <= cloud_offset == 639 ? 0 : cloud_offset + 1'b1;
            if (ocean_phase[2:0] == 7)
                cloud_slow_offset <= cloud_slow_offset == 639 ? 0 : cloud_slow_offset + 1'b1;
        end
    end

    reg [1:0] state;

    reg [9:0] player_x;
    reg [9:0] enemy_x;

    reg [6:0] player_hp;
    reg [6:0] enemy_hp;

    reg [5:0] player_attack;
    reg [1:0] player_attack_kind;
    reg [3:0] combo_window;
    reg kick_queued;
    reg aerial_used;
    reg [5:0] enemy_attack;
    reg [6:0] enemy_cooldown;

    reg [5:0] animation_tick;
    reg [3:0] player_hurt, enemy_hurt;
    reg player_walking, enemy_walking;
    reg [3:0] player_frame, enemy_frame;
    reg [7:0] player_height;
    reg signed [8:0] jump_velocity;
    wire signed [9:0] next_jump_height =
        $signed({2'b00, player_height}) +
        $signed({jump_velocity[8], jump_velocity});

    // Positive height is above the sand. Jump once per fresh Up press.
    always @(posedge clk) begin
        if (reset || (frame_tick && (start || state != PLAY))) begin
            player_height <= 0;
            jump_velocity <= 0;
        end else if (frame_tick) begin
            if (player_height != 0) begin
                if (next_jump_height <= 0) begin
                    player_height <= 0;
                    jump_velocity <= 0;
                end else begin
                    player_height <= next_jump_height[7:0];
                    jump_velocity <= jump_velocity - 1'b1;
                end
            end else if (jump) begin
                player_height <= 17;
                jump_velocity <= 16;
            end
        end
    end

    // Absolute separation lets either fighter stand on either side.
    wire player_face_left = player_x > enemy_x;
    wire enemy_face_left = enemy_x >= player_x;
    wire [9:0] distance_x = player_face_left ? player_x - enemy_x : enemy_x - player_x;
    // Stay inside the stage and keep grounded 32-pixel bodies apart.
    // High jumps can cross; moving away always resolves a landing overlap.
    wire can_move_left = (player_x >= 28) &&
        ((player_x <= enemy_x) || (distance_x >= 36) || (player_height >= 96));
    wire can_move_right = (player_x <= 580) &&
        ((player_x >= enemy_x) || (distance_x >= 36) || (player_height >= 96));
    // One impact tick per move, with separate range, height and damage.
    wire [6:0] player_damage = (player_attack_kind == ATTACK_KICK) ? 7'd15 :
                               (player_attack_kind == ATTACK_AIR) ? 7'd18 : 7'd10;
    wire player_in_range = (player_attack_kind == ATTACK_PUNCH) ?
        ((distance_x <= 80) && (player_height < 48)) :
        (player_attack_kind == ATTACK_KICK) ?
        ((distance_x <= 104) && (player_height < 32)) :
        ((distance_x <= 104) && (player_height != 0) && (player_height <= 84));
    wire player_hit =
        (player_attack == (player_attack_kind == ATTACK_AIR ? 15 : 12)) && player_in_range;
    wire enemy_hit =
        (enemy_attack == 12) && (distance_x <= 72) && (player_height < 32);

    // Advance poses only on VGA frame updates, never on the pixel clock.
    always @(posedge clk) begin
        if (reset || (frame_tick && start)) begin
            animation_tick <= 0;
            player_hurt <= 0;
            enemy_hurt <= 0;
            player_walking <= 0;
            enemy_walking <= 0;
        end else if (frame_tick) begin
            animation_tick <= animation_tick + 1'b1;
            player_walking <= (state == PLAY) && (player_attack == 0) &&
                ((left && !right && can_move_left) ||
                 (right && !left && can_move_right));
            enemy_walking <= (state == PLAY) && (enemy_attack == 0) &&
                             (distance_x > 68);
            if (player_hurt != 0) player_hurt <= player_hurt - 1'b1;
            if (enemy_hurt != 0) enemy_hurt <= enemy_hurt - 1'b1;
            if (state == PLAY && enemy_hit) player_hurt <= 8;
            if (state == PLAY && player_hit) enemy_hurt <= 8;
        end
    end

    // Attack timer 20..16: windup; 15..12: extension (damage at 12);
    // 11..1: recovery. Idle is ~7.5 poses/sec; walking ~15 poses/sec.
    always @* begin
        player_frame = {2'b00, animation_tick[4:3]};
        enemy_frame = {2'b00, animation_tick[4:3]};
        if (player_walking) player_frame = 4 + {2'b00, animation_tick[3:2]};
        if (enemy_walking) enemy_frame = 4 + {2'b00, animation_tick[3:2]};
        if (player_height != 0) player_frame = 5;
        if (player_hurt != 0) player_frame = 11;
        if (enemy_hurt != 0) enemy_frame = 11;
        if (player_attack != 0) begin
            case (player_attack_kind)
                ATTACK_KICK: begin
                    if (player_attack >= 18) player_frame = 8;
                    else if (player_attack >= 10) player_frame = 14;
                    else player_frame = 10;
                end
                ATTACK_AIR: begin
                    if (player_attack >= 16) player_frame = 5;
                    else player_frame = 15;
                end
                default: begin
                    if (player_attack >= 16) player_frame = 8;
                    else if (player_attack >= 12) player_frame = 9;
                    else player_frame = 10;
                end
            endcase
        end
        if (enemy_attack != 0) begin
            if (enemy_attack >= 16) enemy_frame = 8;
            else if (enemy_attack >= 12) enemy_frame = 9;
            else enemy_frame = 10;
        end
        if (state == RESULT) begin
            player_frame = (player_hp == 0) ? 12 : 13;
            enemy_frame = (enemy_hp == 0) ? 12 : 13;
        end
    end

    always @(posedge clk) begin
        if (reset || (frame_tick && start)) begin
            state <= reset ? TITLE : PLAY;

            player_x <= 120;
            enemy_x <= 480;

            player_hp <= 100;
            enemy_hp <= 100;

            player_attack <= 0;
            player_attack_kind <= ATTACK_PUNCH;
            combo_window <= 0;
            kick_queued <= 0;
            aerial_used <= 0;
            enemy_attack <= 0;
            enemy_cooldown <= 60;

        end else if (frame_tick) begin
            case (state)

                TITLE, RESULT: begin end

                PLAY: begin
                    // Attack countdowns.
                    if (player_attack != 0)
                        player_attack <= player_attack - 1'b1;
                    if (combo_window != 0)
                        combo_window <= combo_window - 1'b1;

                    if (player_height == 0) begin
                        aerial_used <= 0;
                        // A flying kick ends on landing rather than hitting again on the sand.
                        if (player_attack_kind == ATTACK_AIR)
                            player_attack <= 0;
                    end else begin
                        kick_queued <= 0;
                        combo_window <= 0;
                    end

                    if (enemy_attack != 0)
                        enemy_attack <= enemy_attack - 1'b1;

                    if (enemy_cooldown != 0)
                        enemy_cooldown <= enemy_cooldown - 1'b1;

                    // Player movement: 4 pixels per update.
                    // Air steering remains available during a flying kick.
                    if (player_attack == 0 || player_height != 0) begin

                        if (left && !right && can_move_left)
                            player_x <= player_x - 4;

                        else if (right && !left && can_move_right)
                            player_x <= player_x + 4;

                    end

                    // A second tap within 12 frames queues a high kick. Start
                    // it after the punch impact, not before its damage tick.
                    if (player_height == 0 && player_attack_kind == ATTACK_PUNCH &&
                        player_attack != 0 && combo_window != 0 && punch)
                        kick_queued <= 1;
                    if (player_height == 0 && player_attack_kind == ATTACK_PUNCH &&
                        player_attack == 8 &&
                        (kick_queued || (punch && combo_window != 0))) begin
                        player_attack <= 24;
                        player_attack_kind <= ATTACK_KICK;
                        kick_queued <= 0;
                        combo_window <= 0;
                    end

                    if (punch) begin
                        if ((player_height != 0 || jump) &&
                            (!aerial_used || player_height == 0)) begin
                            player_attack <= 18;
                            player_attack_kind <= ATTACK_AIR;
                            aerial_used <= 1;
                            kick_queued <= 0;
                            combo_window <= 0;
                        end else if (player_height == 0 && !jump && player_attack == 0) begin
                            player_attack <= 20;
                            player_attack_kind <= ATTACK_PUNCH;
                            combo_window <= 12;
                            kick_queued <= 0;
                        end
                    end

                    // Computer opponent:
                    // approach, stop in range, then attack.
                    if (enemy_attack == 0) begin
                        if (distance_x > 68) begin
                            if (enemy_x > player_x && enemy_x > 24)
                                enemy_x <= enemy_x - 1'b1;
                            else if (enemy_x < player_x && enemy_x < 584)
                                enemy_x <= enemy_x + 1'b1;

                        end else if (enemy_cooldown == 0) begin
                            enemy_attack <= 20;
                            enemy_cooldown <= 60;
                        end
                    end

                    // Apply damage without unsigned underflow.
                    if (player_hit) begin
                        if (enemy_hp <= player_damage)
                            enemy_hp <= 0;
                        else
                            enemy_hp <= enemy_hp - player_damage;
                    end

                    if (enemy_hit) begin
                        if (player_hp <= 10)
                            player_hp <= 0;
                        else
                            player_hp <= player_hp - 10;
                    end

                    // End the match after a lethal hit.
                    if ((player_hit && enemy_hp <= player_damage) ||
                        (enemy_hit && player_hp <= 10)) begin

                        state <= RESULT;
                        player_attack <= 0;
                        player_attack_kind <= ATTACK_PUNCH;
                        combo_window <= 0;
                        kick_queued <= 0;
                        aerial_used <= 0;
                        enemy_attack <= 0;
                    end
                end

                default: state <= TITLE;

            endcase
        end
    end

    wire player_opaque, enemy_opaque;
    wire [11:0] player_rgb, enemy_rgb;
    fighter_sprites sprites(
        .clk(clk), .pixel_x(pixel_x), .pixel_y(pixel_y),
        .player_x(player_x), .enemy_x(enemy_x),
        .player_height(player_height),
        .player_face_left(player_face_left), .enemy_face_left(enemy_face_left),
        .player_frame(player_frame), .enemy_frame(enemy_frame),
        .player_opaque(player_opaque), .enemy_opaque(enemy_opaque),
        .player_rgb(player_rgb), .enemy_rgb(enemy_rgb)
    );

    // Match the background and blanking to the synchronous sprite ROM.
    reg [9:0] draw_x, draw_y;
    reg draw_on;
    always @(posedge clk) begin
        draw_x <= pixel_x;
        draw_y <= pixel_y;
        draw_on <= video_on && !reset;
    end

    arena_video scenery(
        .x(draw_x), .y(draw_y), .video_on(draw_on), .state(state),
        .ocean_phase(ocean_phase), .cloud_offset(cloud_offset),
        .cloud_slow_offset(cloud_slow_offset),
        .player_hp(player_hp), .enemy_hp(enemy_hp),
        .player_x(player_x), .enemy_x(enemy_x),
        .player_hurt(player_hurt), .enemy_hurt(enemy_hurt),
        .player_opaque(player_opaque), .enemy_opaque(enemy_opaque),
        .player_rgb(player_rgb), .enemy_rgb(enemy_rgb), .rgb(rgb)
    );
endmodule
