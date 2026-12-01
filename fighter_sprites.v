// Two read ports share a 4-bit indexed ROM (Vivado block RAM inference).
// Paths are relative to the simulation/run directory. Add both .mem files
// to the Vivado project as Memory Initialization Files.
module fighter_sprites(
    input wire clk,
    input wire [9:0] pixel_x, pixel_y,
    input wire [9:0] player_x, enemy_x,
    input wire [7:0] player_height,
    input wire player_face_left, enemy_face_left,
    input wire [3:0] player_frame, enemy_frame,
    output wire player_opaque, enemy_opaque,
    output wire [11:0] player_rgb, enemy_rgb
);
    (* rom_style = "block" *) reg [3:0] pixels [0:131071];
    reg [11:0] palette [0:15];
    initial begin
        $readmemh("chun_li.mem", pixels);
        $readmemh("chun_li_palette.mem", palette);
    end

    // body_x describes the existing 32-pixel collision box. Artwork is 2x
    // native size, anchored at its center and with feet at screen row 400.
    wire [10:0] player_dx = {1'b0, pixel_x} +
        (player_face_left ? 11'd46 : 11'd48) - {1'b0, player_x};
    wire [10:0] enemy_dx = {1'b0, pixel_x} +
        (enemy_face_left ? 11'd46 : 11'd48) - {1'b0, enemy_x};
    wire [9:0] dy = pixel_y - 10'd208;
    wire [10:0] player_local_y = {1'b0, pixel_y} + {3'b0, player_height};
    wire [10:0] player_dy = player_local_y - 11'd208;
    wire [5:0] player_col = player_face_left ? 6'd63 - player_dx[6:1] : player_dx[6:1];
    wire [5:0] enemy_col = enemy_face_left ? 6'd63 - enemy_dx[6:1] : enemy_dx[6:1];
    wire [6:0] row = dy[7:1];
    wire [16:0] player_addr = {player_frame, player_dy[7:1], player_col};
    wire [16:0] enemy_addr = {enemy_frame, row, enemy_col};
    reg [3:0] player_index, enemy_index;
    reg player_inside, enemy_inside;

    always @(posedge clk) begin
        player_index <= pixels[player_addr];
        enemy_index <= pixels[enemy_addr];
        player_inside <= (player_dx < 128) &&
                         (player_local_y >= 208) && (player_local_y < 400);
        enemy_inside <= (enemy_dx < 128) &&
                        (pixel_y >= 208) && (pixel_y < 400);
    end

    assign player_opaque = player_inside && (player_index != 0);
    assign enemy_opaque = enemy_inside && (enemy_index != 0);
    assign player_rgb = palette[player_index];
    wire [11:0] enemy_color = palette[enemy_index];
    // Turn blue clothing pink while preserving skin, white boots and black.
    assign enemy_rgb = (enemy_color[3:0] > enemy_color[11:8]) ?
                       {enemy_color[3:0], enemy_color[11:8], enemy_color[7:4]} :
                       enemy_color;
endmodule
