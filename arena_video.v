// Combinational 640x480 pixel-art arena. Inputs already match sprite latency.
// Shapes, bit slices and a small font keep the scenery independent of .mem files.
module arena_video(
    input wire [9:0] x, y,
    input wire video_on,
    input wire [1:0] state,
    input wire [7:0] ocean_phase,
    input wire [9:0] cloud_offset, cloud_slow_offset,
    input wire [6:0] player_hp, enemy_hp,
    input wire [9:0] player_x, enemy_x,
    input wire [3:0] player_hurt, enemy_hurt,
    input wire player_opaque, enemy_opaque,
    input wire [11:0] player_rgb, enemy_rgb,
    output reg [11:0] rgb
);
    // Original seven-by-nine serif capitals inspired by classic arcade labels.
    // Wide serifs and tall stems replace the previous square terminal font.
    function [62:0] glyph;
        input [7:0] c;
        begin
            case (c)
                "A": glyph = 63'b0011100_0110110_1100011_1100011_1111111_1100011_1100011_1100011_1110111;
                "B": glyph = 63'b1111110_0110011_0110011_0110011_0111110_0110011_0110011_0110011_1111110;
                "C": glyph = 63'b0011110_0110011_1100001_1100000_1100000_1100000_1100001_0110011_0011110;
                "D": glyph = 63'b1111100_0110110_0110011_0110011_0110011_0110011_0110011_0110110_1111100;
                "E": glyph = 63'b1111111_0110001_0110000_0110010_0111110_0110010_0110000_0110001_1111111;
                "F": glyph = 63'b1111111_0110001_0110000_0110010_0111110_0110010_0110000_0110000_1111000;
                "G": glyph = 63'b0011110_0110011_1100001_1100000_1101111_1100011_1100011_0110011_0011110;
                "H": glyph = 63'b1110111_1100011_1100011_1100011_1111111_1100011_1100011_1100011_1110111;
                "I": glyph = 63'b1111111_0011100_0011100_0011100_0011100_0011100_0011100_0011100_1111111;
                "J": glyph = 63'b0011111_0001100_0001100_0001100_0001100_0001100_1101100_1101100_0111000;
                "K": glyph = 63'b1110111_0110010_0110100_0111000_0111000_0111100_0110110_0110011_1110111;
                "L": glyph = 63'b1111000_0110000_0110000_0110000_0110000_0110000_0110001_0110011_1111111;
                "M": glyph = 63'b1110111_1100011_1110111_1111111_1101011_1100011_1100011_1100011_1110111;
                "N": glyph = 63'b1110011_0110011_0111011_0111011_0111111_0110111_0110111_0110011_1110011;
                "O": glyph = 63'b0011100_0110110_1100011_1100011_1100011_1100011_1100011_0110110_0011100;
                "P": glyph = 63'b1111110_0110011_0110011_0110011_0111110_0110000_0110000_0110000_1111000;
                "Q": glyph = 63'b0011100_0110110_1100011_1100011_1100011_1101011_1100111_0110110_0011111;
                "R": glyph = 63'b1111110_0110011_0110011_0110011_0111110_0111100_0110110_0110011_1110011;
                "S": glyph = 63'b0111110_1100011_1100001_1110000_0111110_0000111_1000011_1100011_0111110;
                "T": glyph = 63'b1111111_1011101_0011100_0011100_0011100_0011100_0011100_0011100_0111110;
                "U": glyph = 63'b1110111_1100011_1100011_1100011_1100011_1100011_1100011_0110110_0011100;
                "V": glyph = 63'b1110111_1100011_1100011_1100011_1100011_0110110_0110110_0011100_0001000;
                "W": glyph = 63'b1110111_1100011_1100011_1100011_1101011_1101011_1111111_1110111_0100010;
                "X": glyph = 63'b1110111_1100011_0110110_0011100_0001000_0011100_0110110_1100011_1110111;
                "Y": glyph = 63'b1110111_1100011_0110110_0011100_0011100_0011100_0011100_0011100_0111110;
                "Z": glyph = 63'b1111111_1000011_0000110_0001100_0011100_0011000_0110000_1100001_1111111;
                default: glyph = 63'b0;
            endcase
        end
    endfunction

    // Evaluated at elaboration only: bake each label into nine 128-bit rows.
    // Runtime text rendering has no division, remainder or character decoder.
    function [1151:0] text_bitmap;
        input [191:0] message;
        input integer length;
        integer character, row, column;
        reg [62:0] bits;
        begin
            text_bitmap = 0;
            for (character = 0; character < 16; character = character + 1) begin
                if (character < length) begin
                    bits = glyph(message >> ((length - 1 - character) * 8));
                    for (row = 0; row < 9; row = row + 1)
                        for (column = 0; column < 7; column = column + 1)
                            text_bitmap[row * 128 + character * 8 + column] =
                                bits[62 - (row * 7 + column)];
                end
            end
        end
    endfunction
    localparam [1151:0] TEXT_CHUN_LI = text_bitmap("CHUN LI", 7);
    localparam [1151:0] TEXT_CPU = text_bitmap("CPU", 3);
    localparam [1151:0] TEXT_PLAYER = text_bitmap("PLAYER", 6);
    localparam [1151:0] TEXT_RIVAL = text_bitmap("RIVAL", 5);
    localparam [1151:0] TEXT_VS = text_bitmap("VS", 2);
    localparam [1151:0] TEXT_SEASIDE = text_bitmap("SEASIDE", 7);
    localparam [1151:0] TEXT_STREET_FIGHTER = text_bitmap("STREET FIGHTER", 14);
    localparam [1151:0] TEXT_START = text_bitmap("DOWN TO START", 13);
    localparam [1151:0] TEXT_DOUBLE_KO = text_bitmap("DOUBLE KO", 9);
    localparam [1151:0] TEXT_YOU_WIN = text_bitmap("YOU WIN", 7);
    localparam [1151:0] TEXT_YOU_LOSE = text_bitmap("YOU LOSE", 8);
    localparam [1151:0] TEXT_RETRY = text_bitmap("DOWN TO RETRY", 13);
    localparam [1151:0] TEXT_LEFT_RIGHT_MOVE = text_bitmap("LEFT RIGHT MOVE", 15);
    localparam [1151:0] TEXT_BTNC_PUNCH = text_bitmap("BTNC PUNCH", 10);

    localparam [1151:0] TEXT_UP_JUMP = text_bitmap("UP JUMP", 7);
    localparam [1151:0] TEXT_DOWN_RESTART = text_bitmap("DOWN RESTART", 12);

    function label_pixel;
        input [1151:0] bitmap;
        input [7:0] width;
        input [9:0] px, py;
        input [9:0] ox, oy;
        input [1:0] zoom;
        reg [9:0] tx, ty;
        begin
            tx = (px - ox) >> zoom;
            ty = (py - oy) >> (zoom + 1);
            label_pixel = 0;
            if (px >= ox && py >= oy && tx < width && ty < 9)
                label_pixel = bitmap[{ty[3:0], tx[6:0]}];
        end
    endfunction
    // Wrap the two cloud layers at screen width with adds/comparisons only.
    wire [10:0] cloud_delta = {1'b0, x} + 11'd640 - {1'b0, cloud_offset};
    wire [10:0] cloud_slow_delta = {1'b0, x} + 11'd640 - {1'b0, cloud_slow_offset};
    wire [9:0] cloud_x = cloud_delta >= 640 ? cloud_delta - 11'd640 : cloud_delta;
    wire [9:0] cloud_slow_x = cloud_slow_delta >= 640 ? cloud_slow_delta - 11'd640 : cloud_slow_delta;
    wire [6:0] ripple_x = x[6:0] + ocean_phase[7:1];
    wire [6:0] backwash_x = x[6:0] - ocean_phase[7:1];
    // Gentle 0..3..0-pixel tide; the standing surface remains at row 400.
    wire [1:0] tide = ocean_phase[7] ? ~ocean_phase[6:5] : ocean_phase[6:5];
    wire [9:0] shoreline = 10'd382 + {6'b0, x[5:4], 2'b0} + {8'b0, tide};
    wire [10:0] player_center = {1'b0, player_x} + 16;
    wire [10:0] enemy_center = {1'b0, enemy_x} + 16;
    wire [10:0] player_shadow_dx = {1'b0, x} + 40 - player_center;
    wire [10:0] enemy_shadow_dx = {1'b0, x} + 40 - enemy_center;
    always @* begin
        // Clear blue sky, growing lighter toward the sea horizon.
        if (y < 144) rgb = 12'h59E;
        else if (y < 192) rgb = 12'h6AF;
        else if (y < 224) rgb = 12'h8CF;
        else rgb = 12'hADE;

        // Stepped sun silhouette, with a warm center.
        if (x >= 514 && x < 570 && y >= 110 && y < 166 &&
            !((x < 522 || x >= 562) && (y < 118 || y >= 158)))
            rgb = 12'hFFE;
        if (x >= 522 && x < 562 && y >= 118 && y < 158)
            rgb = 12'hFE9;

        // Clouds drift right at different speeds, wrapping smoothly offscreen.
        if ((cloud_x >= 30 && cloud_x < 166 && y >= 148 && y < 158) ||
            (cloud_slow_x >= 364 && cloud_slow_x < 468 && y >= 204 && y < 212))
            rgb = 12'hBDE;
        if ((cloud_x >= 38 && cloud_x < 158 && y >= 138 && y < 148) ||
            (cloud_x >= 54 && cloud_x < 94 && y >= 122 && y < 148) ||
            (cloud_x >= 86 && cloud_x < 130 && y >= 130 && y < 148) ||
            (cloud_slow_x >= 372 && cloud_slow_x < 460 && y >= 194 && y < 204) ||
            (cloud_slow_x >= 390 && cloud_slow_x < 426 && y >= 180 && y < 204) ||
            (cloud_slow_x >= 420 && cloud_slow_x < 444 && y >= 188 && y < 204))
            rgb = 12'hFFF;

        // Persistent, softly colored ripples slide horizontally on fixed rows.
        // No vertical row cycling or time-dependent visibility masks.
        if (y >= 240) begin
            if (y < 278) rgb = 12'h278;
            else if (y < 318) rgb = 12'h189;
            else if (y < 354) rgb = 12'h2AB;
            else rgb = 12'h5CD;
            if (y < 243) rgb = 12'h8CD;
            if (y < 354 &&
                ((y[4:0] == 10 && ripple_x >= 8 && ripple_x < 36) ||
                 (y[4:0] == 23 && backwash_x >= 60 && backwash_x < 102)))
                rgb = y < 318 ? 12'h49A : 12'h7CD;
        end

        // One continuous soft foam edge rises/falls gently with the tide.
        if (y >= shoreline - 8 && y < shoreline) rgb = 12'h9DD;
        if (y >= shoreline - 2 && y < shoreline + 2) rgb = 12'hCEF;
        if (y >= shoreline + 2) begin
            if (y < 416) rgb = 12'hDB8;
            else if (y < 448) rgb = 12'hEC9;
            else rgb = 12'hFDA;
            // Sparse sand grains and small ripples, never covering feet.
            if (y[4:0] == 18 && x[5:0] >= 20 && x[5:0] < 24)
                rgb = 12'hCA8;
            if (y[5:0] == 42 && x[6:0] >= 68 && x[6:0] < 84)
                rgb = 12'hDB9;
        end
        // Contact shadows under each fighter (stepped ellipse).
        if (y >= 400 && y < 410 &&
            ((player_shadow_dx < 80 && (y < 407 ||
                (player_shadow_dx >= 12 && player_shadow_dx < 68))) ||
             (enemy_shadow_dx < 80 && (y < 407 ||
                (enemy_shadow_dx >= 12 && enemy_shadow_dx < 68)))))
            rgb = 12'hA87;

        if (player_opaque) rgb = player_hurt != 0 ? 12'hFCC : player_rgb;
        if (enemy_opaque) rgb = enemy_hurt != 0 ? 12'hFCC : enemy_rgb;

        // HUD backing, metallic frames, inward-facing health fills.
        if (y < 80) rgb = 12'h112;
        if (y == 78 || y == 79) rgb = 12'h546;
        if (y >= 30 && y < 56 &&
            ((x >= 24 && x < 232) || (x >= 408 && x < 616)))
            rgb = 12'hBAC;
        if (y >= 33 && y < 53 &&
            ((x >= 27 && x < 229) || (x >= 411 && x < 613)))
            rgb = 12'h111;
        if (y >= 34 && y < 52) begin
            if (x >= 28 && x < 228) begin
                rgb = 12'h422;
                if (x < 28 + player_hp * 2)
                    rgb = player_hp <= 20 ? 12'hF65 : (y < 40 ? 12'hBFE : 12'h3CA);
            end
            if (x >= 412 && x < 612) begin
                rgb = 12'h422;
                if (x >= 612 - enemy_hp * 2)
                    rgb = enemy_hp <= 20 ? 12'hF65 : (y < 40 ? 12'hFDC : 12'hF79);
            end
        end
        // Warm arcade lettering with amber shading and blue offset shadows.
        if (label_pixel(TEXT_CHUN_LI, 56, x, y, 26, 8, 0))
            rgb = y < 16 ? 12'hFEA : 12'hE96;
        if (label_pixel(TEXT_CPU, 24, x, y, 590, 8, 0))
            rgb = y < 16 ? 12'hFEA : 12'hE96;
        if (label_pixel(TEXT_PLAYER, 48, x, y, 26, 58, 0)) rgb = 12'hCCD;
        if (label_pixel(TEXT_RIVAL, 40, x, y, 574, 58, 0)) rgb = 12'hCCD;
        if (label_pixel(TEXT_VS, 16, x, y, 306, 20, 1)) rgb = 12'h247;
        if (label_pixel(TEXT_VS, 16, x, y, 304, 18, 1))
            rgb = y < 34 ? 12'hFEA : 12'hE96;
        if (label_pixel(TEXT_SEASIDE, 56, x, y, 292, 58, 0)) rgb = 12'hDB9;

        // Title/result cards leave the fighters and stage visible below.
        if (state != 1 && x >= 132 && x < 508 && y >= 104 && y < 216) begin
            rgb = 12'h113;
            if (y < 107 || y >= 213) rgb = 12'hC85;
            if (state == 0) begin
                if (label_pixel(TEXT_STREET_FIGHTER, 112, x, y, 210, 119, 1)) rgb = 12'h247;
                if (label_pixel(TEXT_STREET_FIGHTER, 112, x, y, 208, 116, 1))
                    rgb = y < 128 ? 12'hFEA : (y < 140 ? 12'hFB7 : 12'hD85);
                if (label_pixel(TEXT_START, 104, x, y, 216, 172, 1))
                    rgb = y < 188 ? 12'hFEA : 12'hE96;
            end else begin
                if (player_hp == 0 && enemy_hp == 0) begin
                    if (label_pixel(TEXT_DOUBLE_KO, 72, x, y, 250, 119, 1)) rgb = 12'h247;
                    if (label_pixel(TEXT_DOUBLE_KO, 72, x, y, 248, 116, 1))
                        rgb = y < 134 ? 12'hFEA : 12'hE96;
                end else if (enemy_hp == 0) begin
                    if (label_pixel(TEXT_YOU_WIN, 56, x, y, 266, 119, 1)) rgb = 12'h247;
                    if (label_pixel(TEXT_YOU_WIN, 56, x, y, 264, 116, 1))
                        rgb = y < 134 ? 12'hFEA : 12'hE96;
                end else begin
                    if (label_pixel(TEXT_YOU_LOSE, 64, x, y, 258, 119, 1)) rgb = 12'h247;
                    if (label_pixel(TEXT_YOU_LOSE, 64, x, y, 256, 116, 1))
                        rgb = y < 134 ? 12'hFEA : 12'hE96;
                end
                if (label_pixel(TEXT_RETRY, 104, x, y, 216, 172, 1))
                    rgb = y < 188 ? 12'hFEA : 12'hE96;
            end
        end
        if (label_pixel(TEXT_LEFT_RIGHT_MOVE, 120, x, y, 24, 450, 0)) rgb = 12'h654;
        if (label_pixel(TEXT_UP_JUMP, 56, x, y, 196, 450, 0)) rgb = 12'h654;
        if (label_pixel(TEXT_BTNC_PUNCH, 80, x, y, 330, 450, 0)) rgb = 12'h654;
        if (label_pixel(TEXT_DOWN_RESTART, 96, x, y, 520, 450, 0)) rgb = 12'h654;
        if (!video_on) rgb = 12'h000;
    end
endmodule
