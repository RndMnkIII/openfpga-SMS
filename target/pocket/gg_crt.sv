// SPDX-License-Identifier: GPL-3.0-or-later
// gg_crt - enlarged CRT / VGA output of the Game Gear picture for the Analogizer.
// By Javier (RndMnkIII), 2026; adapted from gb_crt.sv of Analogizer_openfpga-GBC (same author).
// The Pocket screen is not touched by this module.
//
// On the SMS video chip a Game Gear picture uses only 160x144 of the raster, a small window on a
// TV. Here its rows go through a ring of 128 rows in RAM and are shown with a video timing of
// their own:
//
//   240p   15.70 kHz, 262 lines          1x (144 lines), 1.5x (216), 5:3 (240)
//   480i   15.73 kHz, 525 lines          3x (432 lines)
//   480p   31.40 kHz, 524 lines          3x (432 lines): YPbPr, or VGA on the SVGA modes
//
// Both timings come from the same clock: a source frame is FRAME clocks of clk. The output frame
// has the same length and is locked a few lines behind the source, so there is no tearing and no
// dropped or repeated frame. When the phase is wrong (start up, a new output mode) whole lines
// are added to or removed from the end of the frames (at most LINE_MAX a frame), and what is left
// below one line is stretched by at most FINE_MAX clocks a frame, so the line rate stays put.
`default_nettype none

module gg_crt #(
    parameter [2:0]  LINE_MAX = 3'd4,
    parameter [19:0] FINE_MAX = 20'd512
) (
    input  wire        clk,              // clk_sys, 53.693175 MHz

    // ------------------------------------------------ source: the VDP raster
    input  wire        ce_w,             // one clk cycle per pixel
    input  wire [11:0] color_w,          // {B, G, R}
    input  wire        hbl_w,
    input  wire        vbl_w,

    // ------------------------------------------------ settings (clk domain, quasi-static)
    input  wire [2:0]  size,             // 0 1x, 1 1.5x, 2 5:3, 3 480i 3x, 4 480p 3x (YPbPr)
    input  wire        wide,             // 0: 10:9 as the handheld's LCD, 1: SMS pixel shape
    input  wire        smooth,           // blend rows on the non-integer sizes
    input  wire [3:0]  video_type,       // Analogizer video type (analogizer.bin)

    // ------------------------------------------------ output
    output reg  [23:0] out_rgb,
    output reg         out_hs,           // VGA: active low
    output reg         out_vs,           // VGA: active low
    output reg         out_cs,           // composite sync, low = sync
    output reg         out_de
);

    localparam [19:0] LINE  = 20'd3420;              // clocks of a source line
    localparam [19:0] FRAME = 20'd896040;            // 3420 x 262
    localparam [19:0] LAG   = 20'd13680;             // 4 source lines behind the VDP

    localparam [1:0] M_240P = 2'd0, M_480I = 2'd1, M_480P = 2'd2, M_VGA = 2'd3;

    // ============================================================ frame buffer
    // A ring of 128 rows of 160 pixels, RGB444. The slowest reading (5:3) is less than 100 rows
    // behind the writing.
    reg [11:0] fb [0:20479];
    reg        src_start = 1'b0;                     // first pixel of a source frame
    reg [14:0] wbase = 15'd0;
    reg [7:0]  wx = 8'd0;
    reg        line_open = 1'b0, first_row = 1'b1;

    always @(posedge clk) begin
        src_start <= 1'b0;
        if (ce_w) begin
            if (vbl_w) begin
                wx <= 8'd0; wbase <= 15'd0; line_open <= 1'b0; first_row <= 1'b1;
            end else if (!hbl_w) begin
                if (wx < 8'd160) begin
                    fb[wbase + {7'd0, wx}] <= color_w;
                    wx <= wx + 8'd1;
                end
                line_open <= 1'b1;
                if (!line_open && first_row) src_start <= 1'b1;
            end else if (line_open) begin            // end of a row
                wx <= 8'd0; line_open <= 1'b0; first_row <= 1'b0;
                wbase <= wbase == 15'd20320 ? 15'd0 : wbase + 15'd160;
            end
        end
    end

    function automatic [14:0] row_addr(input [7:0] y);
        row_addr = {1'b0, y[6:0], 7'd0} + {3'd0, y[6:0], 5'd0};
    endfunction

    reg [14:0] raddr = 15'd0;
    reg [11:0] fb_q;
    always @(posedge clk) fb_q <= fb[raddr];

    // ============================================================ output mode
    // A 31 kHz picture is only sent to a display that asked for it: the SVGA modes, or YPbPr
    // with the 480p size. On any other 15 kHz mode that size shows 480i.
    wire [1:0] mode_req = video_type >= 4'd5 ? M_VGA :
                          (size >= 3'd4 && video_type == 4'd2) ? M_480P :
                          size >= 3'd3 ? M_480I : M_240P;

    reg [1:0] mode = M_240P;
    reg [2:0] size_q = 3'd1;
    reg       wide_q = 1'b0, smooth_q = 1'b0;

    wire interlace = mode == M_480I;
    wire low_rate  = mode == M_240P || mode == M_480I;

    // picture: height in lines, width in clocks, rows per line = S / D
    reg [9:0]  img_h;
    reg [11:0] img_w;
    reg [2:0]  s_num, d_den;
    always @* begin
        if (mode == M_240P) begin
            case (size_q)
                3'd0:    begin img_h = 10'd144; s_num = 3'd1; d_den = 3'd1; img_w = wide_q ? 12'd1600 : 12'd1413; end
                3'd1:    begin img_h = 10'd216; s_num = 3'd2; d_den = 3'd3; img_w = wide_q ? 12'd2400 : 12'd2120; end
                default: begin img_h = 10'd240; s_num = 3'd3; d_den = 3'd5; img_w = wide_q ? 12'd2667 : 12'd2356; end
            endcase
        end else begin
            img_h = 10'd432; s_num = 3'd1; d_den = 3'd3;
            img_w = low_rate ? (wide_q ? 12'd2400 : 12'd2120) : (wide_q ? 12'd1159 : 12'd1024);
        end
    end

    localparam [8:0] SRC_W = 9'd160;
    localparam [7:0] SRC_H = 8'd144;

    // ============================================================ timing
    // ticks per output frame (or field): lines, or half lines when interlaced
    reg [9:0] ticks = 10'd262;

    reg [19:0] period = FRAME;
    reg [19:0] nco = 20'd0;
    reg [19:0] fcnt = 20'd0;             // clocks since the output frame start
    reg [9:0]  tick = 10'd0;
    reg [10:0] hf = 11'd0;               // 480i: half line 0..1049; else the line
    reg        field = 1'b0;
    reg [11:0] cnt = 12'd0;              // clocks inside the output line
    reg [11:0] tcnt = 12'd0;             // clocks inside the tick
    reg [9:0]  vline = 10'd0;            // line since the frame start
    reg        new_line = 1'b0;

    wire step_ev = nco + {10'd0, ticks} >= period;
    wire frame_end = step_ev && tick == ticks - 10'd1;

    // vertical layout: first line and lines of the display area
    wire [9:0] de_first = mode == M_240P ? 10'd19 : mode == M_480I ? (field ? 10'd284 : 10'd21) :
                          mode == M_480P ? 10'd42 : 10'd35;
    wire [9:0] de_lines = interlace || mode == M_240P ? 10'd240 : 10'd480;
    wire [9:0] field_h  = interlace ? {1'b0, img_h[9:1]} : img_h;
    wire [9:0] v_first  = de_first + ((de_lines - field_h) >> 1);

    // ------------------------------------------------- lock to the source
    // Clocks from the output frame start to the first picture line.
    wire [9:0]  first_tick = interlace ? 10'((10'd21 + ((10'd240 - {1'b0, img_h[9:1]}) >> 1)) << 1) : v_first;
    wire [11:0] tick_len = mode == M_240P ? 12'd3420 : mode == M_480I ? 12'd1707 : 12'd1710;
    reg  [19:0] t_first = 20'd0;
    reg  [19:0] target = 20'd0;
    always @(posedge clk) begin
        t_first <= first_tick * tick_len;
        target  <= t_first - LAG;
    end

    // Measured on the first pixel of a source frame. The sums are far too long for one clock of
    // clk_sys, so they are a pipeline: diff, then ahead, then late and err, and the result is
    // taken three clocks after src_start (start_d[2]).
    // The frame being shown may itself be longer or shorter than FRAME (a correction): that part
    // of the error is already dealt with, so every frame can be measured.
    reg signed [21:0] diff = 22'sd0;
    reg  [19:0] ahead = 20'd0;           // 0 .. FRAME-1
    reg         late = 1'b0;             // the output is behind
    reg  [19:0] err = 20'd0;
    reg  [2:0]  start_d = 3'd0;

    wire signed [21:0] diff_w = diff < 0 ? diff + $signed({2'b0, FRAME}) : diff;

    always @(posedge clk) begin
        start_d <= {start_d[1:0], src_start};
        diff  <= $signed({2'b0, fcnt}) - $signed({2'b0, target})
                 - ($signed({2'b0, period}) - $signed({2'b0, FRAME}));
        ahead <= diff_w >= $signed({2'b0, FRAME}) ? 20'(diff_w - $signed({2'b0, FRAME}))
                                                  : 20'(diff_w);
        late  <= ahead > (FRAME >> 1);
        err   <= ahead > (FRAME >> 1) ? FRAME - ahead : ahead;
    end

    wire [2:0]  whole = err >= 20'd13680 ? 3'd4 : err >= 20'd10260 ? 3'd3 :  // lines in err
                        err >= 20'd6840 ? 3'd2 : err >= LINE ? 3'd1 : 3'd0;
    wire [2:0]  lines_now = whole > LINE_MAX ? LINE_MAX : whole;

    reg        corr_pend = 1'b0;         // a correction waits for the next frame
    reg        corr_long = 1'b0;         // 1: longer frame, 0: shorter
    reg [2:0]  corr_lines = 3'd0;        // whole lines
    reg [19:0] corr_fine = 20'd0;        // or clocks, when less than a line is left

    // A line is one tick (240p) or two (480p, VGA, and the half lines of 480i).
    wire [19:0] line_clk = mode_req == M_480I ? 20'd3413 : LINE;
    wire [9:0]  base_ticks = mode_req == M_240P ? 10'd262 : mode_req == M_480I ? 10'd525 : 10'd524;
    wire [9:0]  add_ticks = mode_req == M_240P ? {7'd0, corr_lines} : {6'd0, corr_lines, 1'b0};
    reg  [19:0] delta = 20'd0;           // registered: a product and a sum in one clock is too long
    reg         corr_rdy = 1'b0;         // delta belongs to the pending correction
    always @(posedge clk) delta <= corr_lines == 3'd0 ? corr_fine : 20'(corr_lines * line_clk);

    always @(posedge clk) begin
        new_line <= 1'b0;
        fcnt <= fcnt + 20'd1;
        cnt  <= cnt + 12'd1;
        tcnt <= tcnt + 12'd1;
        nco  <= step_ev ? nco + {10'd0, ticks} - period : nco + {10'd0, ticks};

        corr_rdy <= corr_pend && !frame_end;

        if (start_d[2] && !corr_pend) begin
            corr_pend  <= 1'b1;
            corr_long  <= !late;
            corr_lines <= lines_now;
            corr_fine  <= lines_now != 3'd0 ? 20'd0 : err > FINE_MAX ? FINE_MAX : err;
        end

        if (frame_end) begin
            tick <= 10'd0; tcnt <= 12'd0; fcnt <= 20'd0; nco <= 20'd0;
            period     <= !corr_rdy ? FRAME : corr_long ? FRAME + delta : FRAME - delta;
            ticks      <= !corr_rdy ? base_ticks :
                          corr_long  ? base_ticks + add_ticks : base_ticks - add_ticks;
            corr_pend  <= 1'b0;
            size_q <= size; wide_q <= wide; smooth_q <= smooth;
            mode   <= mode_req;
            if (mode_req != mode) begin                     // restart the raster
                field <= 1'b0; hf <= 11'd0; vline <= 10'd0; cnt <= 12'd0; new_line <= 1'b1;
            end else if (interlace && !field) begin         // second field: mid line
                field <= 1'b1; hf <= 11'd525;
            end else begin
                field <= 1'b0; hf <= 11'd0; vline <= 10'd0; cnt <= 12'd0; new_line <= 1'b1;
            end
        end else if (step_ev) begin
            tick <= tick + 10'd1;
            tcnt <= 12'd0;
            hf   <= hf + 11'd1;
            if (!interlace || hf[0]) begin                  // a line starts
                cnt <= 12'd0; new_line <= 1'b1;
                vline <= interlace ? 10'((hf + 11'd1) >> 1) : 10'(hf + 11'd1);
            end
        end
    end

    // ============================================================ rows of the next line
    // While a line is shown, the two source rows of the next one are read into line buffers.
    wire [9:0] vnext = vline + 10'd1;
    wire       next_in = vnext >= v_first && vnext < v_first + field_h;
    wire [2:0] adv = interlace ? {s_num[1:0], 1'b0} : s_num;        // rows * D per field line

    reg [7:0]  row = 8'd0;               // source row of the next line
    reg [2:0]  acc = 3'd0;               // and its position inside the row, in 1/D
    wire       first = vnext == v_first;
    wire [3:0] asum = {1'b0, acc} + {1'b0, adv};
    wire       wrap = asum >= {1'b0, d_den};
    wire [7:0] row_n = first ? 8'd0 : row + {7'd0, wrap};
    wire [2:0] acc_n = first ? (interlace && field ? s_num : 3'd0) :
                       wrap ? 3'(asum - {1'b0, d_den}) : asum[2:0];
    wire [3:0] reach = {1'b0, acc_n} + {1'b0, s_num};               // end of the output line
    wire [1:0] mix_n = smooth_q && reach > {1'b0, d_den} ? 2'(reach - {1'b0, d_den}) : 2'd0;
    wire [7:0] row_b = row_n + 8'd1 >= SRC_H ? row_n : row_n + 8'd1;

    reg        bank = 1'b0;              // line buffer bank being shown
    reg        fetch = 1'b0, fetch_b = 1'b0;
    reg [7:0]  col = 8'd0;
    reg [7:0]  rowb_q = 8'd0;
    reg        pend_on = 1'b0, show_on = 1'b0;
    reg [1:0]  pend_mix = 2'd0, show_mix = 2'd0;

    reg        we = 1'b0, we_b = 1'b0;
    reg [8:0]  wa = 9'd0;
    reg [11:0] lba [0:511];
    reg [11:0] lbb [0:511];

    always @(posedge clk) begin
        if (new_line) begin
            show_on <= pend_on; show_mix <= pend_mix;
            bank    <= ~bank;
            pend_on <= next_in;
            if (next_in) begin
                row <= row_n; acc <= acc_n;
                pend_mix <= mix_n;
                rowb_q <= row_b;
                fetch <= 1'b1; fetch_b <= 1'b0; col <= 8'd0;
                raddr <= row_addr(row_n);
            end
        end else if (fetch) begin
            if (col == 8'(SRC_W - 9'd1)) begin
                col <= 8'd0;
                if (fetch_b) fetch <= 1'b0;
                else begin fetch_b <= 1'b1; raddr <= row_addr(rowb_q); end
            end else begin
                col <= col + 8'd1;
                raddr <= raddr + 15'd1;
            end
        end
        // the data of raddr arrives one clock later
        we   <= fetch && !new_line;
        we_b <= fetch_b;
        wa   <= {~bank, col};
        if (we && !we_b) lba[wa] <= fb_q;
        if (we &&  we_b) lbb[wa] <= fb_q;
    end

    // ============================================================ horizontal
    wire [11:0] hs_w = mode == M_VGA ? 12'd205 : mode == M_480P ? 12'd126 : 12'd253;
    wire [11:0] de_h = mode == M_VGA ? 12'd307 : mode == M_480P ? 12'd242 : 12'd506;
    wire [11:0] de_w = mode == M_VGA ? 12'd1365 : mode == M_480P ? 12'd1432 : 12'd2828;
    wire [11:0] img_x = de_h + ((de_w - img_w) >> 1);

    reg        h_on = 1'b0;
    reg [11:0] h_n = 12'd0;              // clocks inside the picture
    reg [12:0] h_acc = 13'd0;
    reg [7:0]  x = 8'd0;
    wire [12:0] h_sum = h_acc + {4'd0, SRC_W};

    always @(posedge clk) begin
        if (cnt == img_x) begin
            h_on <= show_on; h_n <= 12'd0; h_acc <= 13'd0; x <= 8'd0;
        end else if (h_on) begin
            h_n <= h_n + 12'd1;
            if (h_n == img_w - 12'd1) h_on <= 1'b0;
            if (h_sum >= {1'b0, img_w}) begin h_acc <= h_sum - {1'b0, img_w}; x <= x + 8'd1; end
            else h_acc <= h_sum;
        end
    end

    // ============================================================ pipeline
    wire de_v = vline >= de_first && vline < de_first + de_lines;
    wire de0  = de_v && cnt >= de_h && cnt < de_h + de_w;

    // syncs
    wire [10:0] hfield = field ? hf - 11'd525 : hf;                // half line inside the field
    wire        i_broad = hfield >= 11'd6 && hfield < 11'd12;
    wire        i_low = hfield < 11'd18 ? tcnt < (i_broad ? 12'd1454 : 12'd123)
                                        : !hf[0] && cnt < hs_w;
    wire [9:0]  vs_lines = mode == M_480P ? 10'd6 : mode == M_VGA ? 10'd2 : 10'd3;
    wire        p_vsync = vline < vs_lines;
    wire        p_low = cnt < (p_vsync ? tick_len - hs_w : hs_w);
    wire        hs0 = interlace ? !hf[0] && cnt < hs_w : cnt < hs_w;
    wire        vs0 = interlace ? i_broad : p_vsync;
    wire        cs0 = ~(interlace ? i_low : p_low);

    // stage 1: line buffers
    reg [11:0] qa, qb;
    reg        on1 = 1'b0, de1 = 1'b0, hs1 = 1'b0, vs1 = 1'b0, cs1 = 1'b1;
    always @(posedge clk) begin
        qa <= lba[{bank, x}];
        qb <= lbb[{bank, x}];
        {on1, de1, hs1, vs1, cs1} <= {h_on, de0, hs0, vs0, cs0};
    end

    // stage 2
    function automatic [23:0] colour(input [11:0] p);           // p = {B, G, R}
        colour = {{2{p[3:0]}}, {2{p[7:4]}}, {2{p[11:8]}}};
    endfunction

    reg [23:0] ca, cb;
    reg [1:0]  k2 = 2'd0;
    reg        half2 = 1'b0;
    reg        de2 = 1'b0, hs2 = 1'b0, vs2 = 1'b0, cs2 = 1'b1;
    always @(posedge clk) begin
        ca <= on1 ? colour(qa) : 24'd0;
        cb <= on1 ? colour(qb) : 24'd0;
        k2 <= show_mix;
        half2 <= d_den == 3'd3;             // 1.5x: the two rows share the line in halves
        {de2, hs2, vs2, cs2} <= {de1, hs1, vs1, cs1};
    end

    // stage 3: blend
    function automatic [7:0] blend(input [7:0] a, input [7:0] b, input [1:0] k, input half);
        reg [9:0]  sum;
        reg [19:0] third;
        begin
            sum = k == 2'd1 ? {1'b0, a, 1'b0} + {2'd0, b} : {1'b0, b, 1'b0} + {2'd0, a};
            third = sum * 20'd683;          // / 3, exact for sums up to 765
            if (k == 2'd0)  blend = a;
            else if (half)  blend = 8'(({1'b0, a} + {1'b0, b}) >> 1);
            else            blend = third[18:11];
        end
    endfunction

    wire vga = mode == M_VGA;
    always @(posedge clk) begin
        out_rgb <= !de2 ? 24'd0 : {blend(ca[23:16], cb[23:16], k2, half2),
                                   blend(ca[15:8],  cb[15:8],  k2, half2),
                                   blend(ca[7:0],   cb[7:0],   k2, half2)};
        out_de <= de2;
        out_hs <= hs2 ^ vga;
        out_vs <= vs2 ^ vga;
        out_cs <= cs2;
    end

endmodule

`default_nettype wire
