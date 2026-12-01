// code for the top-level module of the Street Fighter game
module top #(
    parameter integer DEBOUNCE_CYCLES = 500000
)(
    input wire CLK100MHZ,
    input wire BTNL, BTNR, BTNC, BTNU, BTND,
    input wire SW0,

    output wire VGA_HS, VGA_VS,
    output wire [3:0] VGA_R, VGA_G, VGA_B
);

    // Power-on reset and synchronized switch reset.
    reg [7:0] powerup = 0;

    (* ASYNC_REG = "TRUE" *)
    reg [1:0] reset_sync = 0;

    always @(posedge CLK100MHZ) begin
        if (!(&powerup))
            powerup <= powerup + 1'b1;

        reset_sync <= {reset_sync[0], SW0};
    end

    wire reset = !(&powerup) || reset_sync[1];

    // Keep everything on the 100 MHz clock.
    // Enable pixel updates once every four cycles: 25 MHz.
    reg [1:0] pixel_div;
    wire pixel_ce = (pixel_div == 3);

    reg [9:0] pixel_x;
    reg [9:0] pixel_y;

    always @(posedge CLK100MHZ) begin
        if (reset) begin
            pixel_div <= 0;
            pixel_x <= 0;
            pixel_y <= 0;
        end else begin
            pixel_div <= pixel_div + 1'b1;

            if (pixel_ce) begin
                if (pixel_x == 799) begin
                    pixel_x <= 0;

                    if (pixel_y == 524)
                        pixel_y <= 0;
                    else
                        pixel_y <= pixel_y + 1'b1;
                end else begin
                    pixel_x <= pixel_x + 1'b1;
                end
            end
        end
    end

    // 640x480 VGA, approximately 59.5 frames per second.
    // Delay sync by the same 100 MHz cycle as the sprite ROM and background.
    reg hsync_delayed = 1'b1;
    reg vsync_delayed = 1'b1;
    always @(posedge CLK100MHZ) begin
        hsync_delayed <= !((pixel_x >= 656) && (pixel_x < 752));
        vsync_delayed <= !((pixel_y >= 490) && (pixel_y < 492));
    end
    assign VGA_HS = hsync_delayed;
    assign VGA_VS = vsync_delayed;

    wire video_on =
        (pixel_x < 640) && (pixel_y < 480);

    // Update the game once per frame, outside the visible area.
    wire frame_tick =
        pixel_ce && (pixel_x == 0) && (pixel_y == 480);

    // Button order: down=start/restart, center=punch, up=jump, right, left.
    (* ASYNC_REG = "TRUE" *)
    reg [4:0] buttons_meta, buttons_sync;

    reg [4:0] candidate;
    reg [4:0] buttons;
    reg [4:0] buttons_old;
    reg [18:0] debounce_count;

    always @(posedge CLK100MHZ) begin
        if (reset) begin
            buttons_meta <= 0;
            buttons_sync <= 0;
            candidate <= 0;
            buttons <= 0;
            buttons_old <= 0;
            debounce_count <= 0;
        end else begin
            buttons_meta <= {BTND, BTNC, BTNU, BTNR, BTNL};
            buttons_sync <= buttons_meta;
            buttons_old <= buttons;

            // Accept button states after 5 ms without changes.
            if (buttons_sync != candidate) begin
                candidate <= buttons_sync;
                debounce_count <= 0;
            end else if (debounce_count == DEBOUNCE_CYCLES - 1) begin
                buttons <= candidate;
            end else begin
                debounce_count <= debounce_count + 1'b1;
            end
        end
    end

    // Save presses until the next game update.
    reg punch_pending;
    reg jump_pending;
    reg start_pending;

    always @(posedge CLK100MHZ) begin
        if (reset) begin
            punch_pending <= 0;
            jump_pending <= 0;
            start_pending <= 0;
        end else begin
            if (frame_tick) begin
                punch_pending <= 0;
                jump_pending <= 0;
                start_pending <= 0;
            end

            if (buttons[3] && !buttons_old[3])
                punch_pending <= 1;

            if (buttons[2] && !buttons_old[2])
                jump_pending <= 1;

            if (buttons[4] && !buttons_old[4])
                start_pending <= 1;
        end
    end

    wire [11:0] rgb;

    core game(
        .clk(CLK100MHZ),
        .reset(reset),
        .frame_tick(frame_tick),

        .left(buttons[0]),
        .right(buttons[1]),
        .punch(punch_pending),
        .jump(jump_pending),
        .start(start_pending),

        .pixel_x(pixel_x),
        .pixel_y(pixel_y),
        .video_on(video_on),
        .rgb(rgb)
    );

    assign VGA_R = rgb[11:8];
    assign VGA_G = rgb[7:4];
    assign VGA_B = rgb[3:0];

endmodule
