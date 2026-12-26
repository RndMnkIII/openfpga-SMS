`timescale 1ns/1ns
// Testbench of gg_crt: the SMS VDP raster carrying a Game Gear picture, and checks on the output:
// geometry of every picture line, source rows in order, one source frame per output field
// (no tearing), line and field periods, and the distance to the source.
module tb #(parameter int SETTLE = 70);
    reg clk = 0;
    always #1 clk = ~clk;

    int size = 1, vt = 0, wide = 0, phase = 100000;
    initial begin
        void'($value$plusargs("size=%d", size));
        void'($value$plusargs("vt=%d", vt));
        void'($value$plusargs("wide=%d", wide));
        void'($value$plusargs("phase=%d", phase));
    end

    // ---------------------------------------------------------------- source
    int hc = 0, vc = 0, div = 0, frame = 0, wait_n = 0;
    reg ce_w = 0, hbl_w = 1, vbl_w = 1;
    reg [11:0] color_w = 0;
    always @(posedge clk) begin
        ce_w <= 0;
        if (wait_n < phase) wait_n <= wait_n + 1;
        else if (div == 9) begin
            int x, y;
            div <= 0; ce_w <= 1;
            x = hc; y = vc - 24;
            hbl_w <= !(hc < 160); vbl_w <= !(vc >= 24 && vc < 168);
            color_w <= {1'b1, y[6:4], y[3:0], frame[0], x[2:0]};   // {B, G, R}
            if (hc == 341) begin
                hc <= 0;
                if (vc == 261) begin vc <= 0; frame <= frame + 1; end else vc <= vc + 1;
            end else hc <= hc + 1;
        end else div <= div + 1;
    end

    // ---------------------------------------------------------------- device
    wire [23:0] rgb;
    wire hs, vs, cs, de;
    gg_crt dut (
        .clk(clk), .ce_w(ce_w), .color_w(color_w), .hbl_w(hbl_w), .vbl_w(vbl_w),
        .size(3'(size)), .wide(wide[0]), .smooth(1'b0), .video_type(4'(vt)),
        .out_rgb(rgb), .out_hs(hs), .out_vs(vs), .out_cs(cs), .out_de(de)
    );

    // ---------------------------------------------------------------- expected
    int mode, exp_lines, exp_w, s, d;
    initial begin
        #1;
        mode = vt >= 5 ? 3 : (size >= 4 && vt == 2) ? 2 : size >= 3 ? 1 : 0;
        if (mode == 0) begin
            if (size == 0)      begin exp_lines = 144; s = 1; d = 1; exp_w = wide ? 1600 : 1413; end
            else if (size == 1) begin exp_lines = 216; s = 2; d = 3; exp_w = wide ? 2400 : 2120; end
            else                begin exp_lines = 240; s = 3; d = 5; exp_w = wide ? 2667 : 2356; end
        end else begin
            exp_lines = 432; s = 1; d = 3;
            exp_w = mode == 1 ? (wide ? 2400 : 2120) : (wide ? 1159 : 1024);
        end
        if (mode == 1) exp_lines = exp_lines / 2;
    end

    // ---------------------------------------------------------------- checks
    longint t = 0, t_src = 0, t_field = 0, t_line = 0;
    int errors = 0, checks = 0, fields = 0;
    int n = 0, lx = 0, px = 0, steps = 0, ly = 0, lines = 0, fid = 0, field_id = 0, des = 0;
    reg hs_d = 0, vs_d = 0, old_vbl = 1;
    reg settled = 0;
    int minlag = 1000000000, maxlag = -1000000000, minper = 1000000000, maxper = 0;

    always @(posedge clk) begin
        if (ce_w) begin
            old_vbl <= vbl_w;
            if (old_vbl && !vbl_w) t_src <= t;
        end
    end

    task automatic fail(string m, int got, int want);
        errors++;
        if (errors < 15) $display("  FAIL field %0d line %0d: %s = %0d, expected %0d", fields, lines, m, got, want);
    endtask

    wire vga_inv = vt >= 5;
    wire hsn = hs ^ vga_inv, vsn = vs ^ vga_inv;
    reg in_line = 0;
    always @(posedge clk) begin
        t <= t + 1;
        settled <= fields > SETTLE;
        hs_d <= hsn; vs_d <= vsn;
        if (de && rgb != 0) begin
            int y, x, f;
            y = {rgb[2:0], rgb[11:8]};      // row mod 128
            x = rgb[18:16];                  // column mod 8
            f = rgb[19];
            if (n == 0) begin
                ly = y; px = x; steps = 0; lx = x; fid = f;
                if (lines == 0) begin
                    field_id = f;
                    if (settled) begin
                        int lag;
                        lag = int'(t - t_src);
                        if (lag < minlag) minlag = lag;
                        if (lag > maxlag) maxlag = lag;
                    end
                end
            end else begin
                if (y != ly && settled) fail("row inside a line", y, ly);
                if (x != px) begin
                    steps++;
                    if (x != (px + 1) % 8 && settled) fail("column step", x, (px + 1) % 8);
                end
                px = x;
            end
            n++;
        end else if (n != 0) begin
            if (settled) begin
                int p, want;
                p = mode == 1 ? 2 * lines + (ly_field() ? 1 : 0) : lines;
                want = (p * s) / d;
                checks++;
                if (n != exp_w) fail("width", n, exp_w);
                if (lx != 0) fail("first column", lx, 0);
                if (steps != 159) fail("columns", steps + 1, 160);
                if (ly != want % 128) fail("source row", ly, want % 128);
                if (fid != field_id) fail("frame inside a field (tearing)", fid, field_id);
            end
            lines++;
            n = 0;
        end
        // new field: the vertical sync starts
        if (vsn && !vs_d && t - t_field > 100000) begin
            if (settled && fields > SETTLE + 2) begin
                int per;
                per = int'(t - t_field);
                if (per < minper) minper = per;
                if (per > maxper) maxper = per;
                if (lines != exp_lines) fail("picture lines", lines, exp_lines);
            end
            t_field <= t;
            fields++;
            lines = 0;
        end
    end
    function automatic bit ly_field();
        return dut.field;
    endfunction

    // the line period must not move, not even while the lock is being sought
    longint t_hs = 0;
    int hmin = 1000000, hmax = 0;
    always @(posedge clk) begin
        if (hsn && !hs_d) begin
            if (fields > 2) begin
                int hp;
                hp = int'(t - t_hs);
                if (hp < hmin) hmin = hp;
                if (hp > hmax) hmax = hp;
            end
            t_hs <= t;
        end
    end

    initial begin
        wait (fields > SETTLE + 12);
        $display("  line %0d..%0d clk", hmin, hmax);
        if (hmax - hmin > (mode == 1 ? 24 : 6)) begin errors++; $display("  FAIL line period moves"); end
        $display("size %0d vt %0d wide %0d phase %0d: mode %0d, %0d lines checked, field %0d..%0d clk, first line %0d..%0d clk behind the source, %0d errors",
                 size, vt, wide, phase, mode, checks, minper, maxper, minlag, maxlag, errors);
        if (minlag < 12000 || maxlag > 18000) begin errors++; $display("  FAIL distance to the source"); end
        if (maxper - minper > 8) begin errors++; $display("  FAIL field length is not steady"); end
        if (errors != 0 || checks < 1000) $fatal(1, "FAIL");
        $finish;
    end
    initial begin #2000000000; $fatal(1, "timeout"); end
endmodule
