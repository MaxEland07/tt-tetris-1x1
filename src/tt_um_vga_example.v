/*
 * Tetris attempt, 1x1 version.  Same game and picture as the 1x2 design.
 *
 * The 10 x 20 grid is a 20-stage shift register of 10-bit rows that rotates in
 * step with the raster, so only the row at the head of the chain is ever read.
 * This replaces the 200:1 random-access reads, the per-cell write decode, and
 * the per-row shift muxes.  Cell coordinates come from counters, not dividers.
 *
 *   displayed lines 240..439  one rotation every 10 lines (20 = back home)
 *   end of line 480           one 20-clock rotation that locks / clears / wipes
 *
 * GAME_FIX = 1 stops blocks entering settled cells and always respawns in column 5.
 * GAME_FIX = 0 reproduces the 1x2 design's behaviour (for equivalence checks).
 */
`default_nettype none

module tt_um_trynnagetmyxboxback_tetris_attempt #(parameter GAME_FIX = 1) (
    input  wire [7:0] ui_in,
    output wire [7:0] uo_out,
    input  wire [7:0] uio_in,
    output wire [7:0] uio_out,
    output wire [7:0] uio_oe,
    input  wire       ena,
    input  wire       clk,
    input  wire       rst_n
);
    // two-flop synchronisers on the buttons
    reg [2:0] btn_m, btn;
    always @(posedge clk) begin
        btn_m <= ui_in[2:0];
        btn   <= btn_m;
    end
    wire move_left     = btn[0];
    wire move_right    = btn[1];
    wire move_downfast = btn[2];

    wire       hsync, vsync, video_active;
    wire [9:0] pix_x, pix_y;
    hvsync_generator hvsync_gen (
        .clk(clk), .reset(~rst_n), .hsync(hsync), .vsync(vsync),
        .display_on(video_active), .hpos(pix_x), .vpos(pix_y)
    );
    // decoded one pixel early and registered: line_end is high while pix_x == 799
    wire pre_end = (pix_x == 10'd798);
    reg  line_end;
    always @(posedge clk) line_end <= pre_end & rst_n;

    reg       vsync_q;
    reg [7:0] frame;
    wire frame_tick = vsync_q & ~vsync;
    always @(posedge clk) begin
        vsync_q <= vsync;
        if (~rst_n)          frame <= 8'd0;
        else if (frame_tick) frame <= frame + 8'd1;
    end

// ------------------------------------------------------- raster cell counters
    reg       in_col;               // pixel is inside the 10 columns
    reg [3:0] xsub, gcol;
    always @(posedge clk) begin
        if (~rst_n) begin
            in_col <= 1'b0; xsub <= 4'd0; gcol <= 4'd0;
        end else if (pix_x == 10'd269) begin
            in_col <= 1'b1; xsub <= 4'd0; gcol <= 4'd0;
        end else if (in_col) begin
            if (xsub == 4'd9) begin
                xsub <= 4'd0;
                gcol <= gcol + 4'd1;
                if (gcol == 4'd9) in_col <= 1'b0;
            end else xsub <= xsub + 4'd1;
        end
    end

    reg       in_row;               // line is inside the 20 rows
    reg [3:0] ysub;
    reg [4:0] row;                  // which grid row is at the head of the chain
    reg       busy;                 // fast update pass in progress
    reg       init;                 // grid not cleared since reset
    wire      need_pass;
    reg  row_step;                  // registered because it drives all 200 cells
    always @(posedge clk) row_step <= pre_end && in_row && (ysub == 4'd9) && rst_n;
    wire shift      = busy | row_step;
    wire last_row   = (row == 5'd19);
    always @(posedge clk) begin
        if (~rst_n) begin
            in_row <= 1'b0; ysub <= 4'd0; row <= 5'd0; busy <= 1'b1; init <= 1'b1;
        end else begin
            if (line_end) begin
                if (pix_y == 10'd239) in_row <= 1'b1;
                if (in_row) ysub <= (ysub == 4'd9) ? 4'd0 : ysub + 4'd1;
                if (row_step && last_row) in_row <= 1'b0;
                if (pix_y == 10'd480) busy <= need_pass;
            end
            if (shift) row <= last_row ? 5'd0 : row + 5'd1;
            if (busy && last_row) begin busy <= 1'b0; init <= 1'b0; end
        end
    end

// ----------------------------------------------------------------- falling block
    reg [8:0] box_y;
    reg [3:0] fcol;
    reg       left_q, right_q;
    wire left_press  = move_left  & ~left_q;
    wire right_press = move_right & ~right_q;

    reg [199:0] chain;              // [9:0] is the head row
    reg [9:0]   prev;               // row that was at the head one step ago
    wire [9:0] head = chain[9:0];
    wire [9:0] nxt  = chain[19:10];

    wire [9:0] dy       = pix_y - {1'b0, box_y};
    wire       in_fall  = in_col && (gcol == fcol) && (dy < 10'd10);

    // facts gathered while the frame is drawn, used at the end of the frame
    reg       above, below_occ, left_occ, right_occ, spawn_free, any_full;
    reg [4:0] frow, clr_row;
    wire [9:0] fsel = 10'd1 << fcol;
    always @(posedge clk) begin
        if (~rst_n) begin
            above <= 1'b1; below_occ <= 1'b0; left_occ <= 1'b0; right_occ <= 1'b0;
            spawn_free <= 1'b1; any_full <= 1'b0; frow <= 5'd0; clr_row <= 5'd0;
        end else begin
            if (line_end && dy == 10'd0) begin
                above     <= ~in_row;
                frow      <= row;
                // above the field the cell underneath is in row 0, which is at the head
                below_occ <= |((in_row ? nxt : (GAME_FIX != 0) ? head : 10'd0) & fsel);
                left_occ  <= in_row & |(head & {1'b0, fsel[9:1]});
                right_occ <= in_row & |(head & {fsel[8:0], 1'b0});
            end
            if (row_step && row == 5'd0) spawn_free <= ~head[5];
            if (row_step && (&head)) begin any_full <= 1'b1; clr_row <= row; end
            else if (frame_tick) any_full <= 1'b0;
        end
    end
    // a step is at most 5 pixels, so every block enters row 0 from 235..239
    wire free_fall = above && ((GAME_FIX == 0) || (box_y < 9'd235));
    wire can_fall  = (box_y < 9'd430) && (free_fall || ~below_occ);
    wire landed    = ~can_fall;
    assign need_pass = any_full | landed;

    // what is written back at the tail as each row leaves the head
    // game over: the spawn cell is taken, or the block cannot enter the field
    wire wipe = init | (~any_full & (~spawn_free | ((GAME_FIX != 0) & above)));
    reg [9:0] tail;
    always @(*) begin
        if (~busy)         tail = head;
        else if (wipe)     tail = 10'd0;
        else if (any_full) tail = (row == 5'd0)    ? 10'd0 :
                                  (row <= clr_row) ? prev  : head;
        else               tail = (row == frow) ? (head | fsel) : head;
    end
    always @(posedge clk) if (shift) begin
        chain <= {tail, chain[199:10]};
        prev  <= head;
    end

    wire go_left  = left_press  && (fcol != 4'd0) && !(GAME_FIX != 0 && left_occ);
    wire go_right = right_press && (fcol != 4'd9) && !(GAME_FIX != 0 && right_occ);
    // a sideways step takes the whole frame, so the row that was checked is the row it lands in
    wire hold = (GAME_FIX != 0) && (go_left | go_right);

    always @(posedge clk) begin
        if (~rst_n)
            box_y <= 9'd40;
        else if (frame_tick && ~any_full)
            box_y <= ~can_fall ? 9'd40 :
                     hold      ? box_y : box_y + (move_downfast ? 9'd5 : 9'd2);
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            fcol <= 4'd5; left_q <= 1'b0; right_q <= 1'b0;
        end else if (frame_tick) begin
            left_q  <= move_left;
            right_q <= move_right;
            if (landed && (GAME_FIX != 0)) fcol <= 4'd5;
            else if (go_left)              fcol <= fcol - 4'd1;
            else if (go_right)             fcol <= fcol + 4'd1;
            else if (landed)               fcol <= 4'd5;
        end
    end

// ------------------------------------------------------------------ picture
    wire [7:0] ramp = pix_x[7:0] + pix_y[7:0] + frame;
    wire [5:0] rgb  = {ramp[7:6], ramp[5:4], ~ramp[7:6]} ^ {6{ui_in[7]}};
    wire [5:0] bg   = video_active ? rgb : 6'd0;

    wire in_box  = (pix_x >= 10'd20)  && (pix_x < 10'd620) && (pix_y >= 10'd20) && (pix_y < 10'd460);
    wire in_well = (pix_x >= 10'd266) && (pix_x < 10'd374) && (pix_y >= 10'd36) && (pix_y < 10'd444);
    wire in_wi   = in_col && (pix_y >= 10'd40) && (pix_y < 10'd440);
    wire settled = in_col && in_row && |(head & (10'd1 << gcol));

    reg [5:0] px;                   // {R, G, B}, registered: no glitches at the pins
    always @(posedge clk) begin
        if (~rst_n)                 px <= 6'd0;
        else if (in_well && ~in_wi) px <= 6'd0;
        else if (in_fall | settled) px <= 6'b110000;
        else if (in_box)            px <= 6'b111111;
        else                        px <= bg;
    end

    assign uo_out  = {hsync, px[0], px[2], px[4], vsync, px[1], px[3], px[5]};
    assign uio_out = 8'h00;
    assign uio_oe  = 8'h00;

    wire _unused_ok = &{ena, ui_in[6:3], uio_in, ramp[3:0], 1'b0};
endmodule
