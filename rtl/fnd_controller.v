`timescale 1ns / 1ps

module fnd_controller #(
    parameter MSEC_WIDTH = 7,
              SEC_WIDTH = 6,
              MIN_WIDTH = 6,
              HOUR_WIDTH = 5
) (
    input clk,
    input reset,

    input [MSEC_WIDTH-1:0] msec,
    input [ SEC_WIDTH-1:0] sec,
    input [ MIN_WIDTH-1:0] min,
    input [HOUR_WIDTH-1:0] hour,
    input                  display_mode,

    input [ 8:0] sr04_dist,
    input [13:0] dht11_data,

    input [1:0] main_mode,

    output [3:0] fnd_com,
    output [7:0] fnd_data
);

    wire       w_1kHz;
    wire [2:0] w_digit_sel;

    wire [3:0] w_msec_digit_1, w_msec_digit_10;
    wire [3:0] w_sec_digit_1, w_sec_digit_10;
    wire [3:0] w_min_digit_1, w_min_digit_10;
    wire [3:0] w_hour_digit_1, w_hour_digit_10;
    wire       w_dot_onoff;
    wire [3:0] w_time_bcd_out;

    wire [13:0] w_sensor_val;
    wire [ 3:0] w_sens_digit_1, w_sens_digit_10, w_sens_digit_100, w_sens_digit_1000;
    wire [ 3:0] w_sens_bcd_out;

    wire [3:0] final_bcd;

    clk_div U_CLK_DIV (
        .clk   (clk),
        .reset (reset),
        .o_1kHz(w_1kHz)
    );

    counter_8 U_COUNTER_8 (
        .clk      (w_1kHz),
        .reset    (reset),
        .digit_sel(w_digit_sel)
    );

    decoder_2x4 U_DECODER_2x4 (
        .digit_sel(w_digit_sel[1:0]),
        .fnd_com  (fnd_com)
    );

    comparator_dot U_COMP_DOT (
        .msec     (msec),
        .dot_onoff(w_dot_onoff)
    );

    digit_splitter_time #(
        .BIT_WIDTH(MSEC_WIDTH)
    ) U_DIGIT_SPLITTER_MSEC (
        .ds_in(msec),
        .digit_1(w_msec_digit_1),
        .digit_10(w_msec_digit_10)
    );

    digit_splitter_time #(
        .BIT_WIDTH(SEC_WIDTH)
    ) U_DIGIT_SPLITTER_SEC (
        .ds_in(sec),
        .digit_1(w_sec_digit_1),
        .digit_10(w_sec_digit_10)
    );

    digit_splitter_time #(
        .BIT_WIDTH(MIN_WIDTH)
    ) U_DIGIT_SPLITTER_MIN (
        .ds_in(min),
        .digit_1(w_min_digit_1),
        .digit_10(w_min_digit_10)
    );

    digit_splitter_time #(
        .BIT_WIDTH(HOUR_WIDTH)
    ) U_DIGIT_SPLITTER_HOUR (
        .ds_in(hour),
        .digit_1(w_hour_digit_1),
        .digit_10(w_hour_digit_10)
    );

    wire [3:0] w_msec_sec, w_min_hour;

    mux_8x1 U_MUX_8x1_MSEC_SEC (
        .sel    (w_digit_sel),
        .in_0   (w_msec_digit_1),
        .in_1   (w_msec_digit_10),
        .in_2   (w_sec_digit_1),
        .in_3   (w_sec_digit_10),
        .in_4   (4'hf),
        .in_5   (4'hf),
        .in_6   (w_dot_onoff ? 4'hC : 4'hF),
        .in_7   (4'hf),
        .mux_out(w_msec_sec)
    );

    mux_8x1 U_MUX_8x1_MIN_HOUR (
        .sel    (w_digit_sel),
        .in_0   (w_min_digit_1),
        .in_1   (w_min_digit_10),
        .in_2   (w_hour_digit_1),
        .in_3   (w_hour_digit_10),
        .in_4   (4'hf),
        .in_5   (4'hf),
        .in_6   (w_dot_onoff ? 4'hC : 4'hF),
        .in_7   (4'hf),
        .mux_out(w_min_hour)
    );

    assign w_time_bcd_out = (display_mode) ? w_min_hour : w_msec_sec;

    assign w_sensor_val   = (main_mode[0]) ? dht11_data : {5'b0, sr04_dist};

    digit_splitter_sensor U_DS_SENSOR (
        .seg_data  (w_sensor_val),
        .digit_1   (w_sens_digit_1),
        .digit_10  (w_sens_digit_10),
        .digit_100 (w_sens_digit_100),
        .digit_1000(w_sens_digit_1000)
    );

    wire is_err = (w_sensor_val == 14'd511 && main_mode == 2'b10);

    wire [3:0] mux_sens_1    = is_err ? 4'hA : w_sens_digit_1;    // 'r'
    wire [3:0] mux_sens_10   = is_err ? 4'hA : w_sens_digit_10;   // 'r'
    wire [3:0] mux_sens_100  = is_err ? 4'hE : w_sens_digit_100;  // 'e'
    wire [3:0] mux_sens_1000 = is_err ? 4'hF : w_sens_digit_1000; // ' '

    mux_4x1 U_MUX_4x1_SENSOR (
        .sel       (w_digit_sel[1:0]),
        .digit_1   (mux_sens_1),
        .digit_10  (mux_sens_10),
        .digit_100 (mux_sens_100),
        .digit_1000(mux_sens_1000),
        .mux_out   (w_sens_bcd_out)
    );

    assign final_bcd = (main_mode[1] == 1'b0) ? w_time_bcd_out : w_sens_bcd_out;

    bcd U_BCD (
        .bcd_in (final_bcd),
        .bcd_out(fnd_data)
    );

endmodule

module clk_div (
    input  clk,
    input  reset,
    output o_1kHz
);

    reg [15:0] counter_reg;
    reg clk_reg;

    assign o_1kHz = clk_reg;

    always @(posedge clk, posedge reset) begin
        if (reset) begin
            counter_reg <= 0;
            clk_reg <= 1'b0;
        end else begin
            counter_reg <= counter_reg + 1;
            if (counter_reg == (50000 - 1)) begin
                counter_reg <= 0;
                clk_reg     <= ~clk_reg;
            end
        end
    end

endmodule

module counter_8 (
    input        clk,
    input        reset,
    output [2:0] digit_sel
);

    reg [2:0] counter_reg;

    assign digit_sel = counter_reg;

    always @(posedge clk, posedge reset) begin
        if (reset) counter_reg <= 0;
        else counter_reg <= counter_reg + 1;
    end

endmodule

module decoder_2x4 (
    input      [1:0] digit_sel,
    output reg [3:0] fnd_com
);

    always @(digit_sel) begin
        case (digit_sel)
            2'b00:   fnd_com = 4'b1110;
            2'b01:   fnd_com = 4'b1101;
            2'b10:   fnd_com = 4'b1011;
            2'b11:   fnd_com = 4'b0111;
            default: fnd_com = 4'b1110;
        endcase
    end

endmodule

module comparator_dot #(
    parameter MSEC_WIDTH = 7
) (
    input [MSEC_WIDTH-1:0] msec,
    output                 dot_onoff
);

    assign dot_onoff = (msec < 50);

endmodule

module digit_splitter_time #(
    parameter BIT_WIDTH = 7
) (
    input  [BIT_WIDTH-1:0] ds_in,
    output [          3:0] digit_1,
    output [          3:0] digit_10
);

    assign digit_1  = (ds_in) % 10;
    assign digit_10 = (ds_in / 10) % 10;

endmodule

module digit_splitter_sensor (
    input  [13:0] seg_data,
    output [ 3:0] digit_1,
    output [ 3:0] digit_10,
    output [ 3:0] digit_100,
    output [ 3:0] digit_1000
);

    assign digit_1    = (seg_data) % 10;
    assign digit_10   = (seg_data / 10) % 10;
    assign digit_100  = (seg_data / 100) % 10;
    assign digit_1000 = (seg_data / 1000) % 10;

endmodule

module mux_8x1 (
    input      [2:0] sel,
    input      [3:0] in_0,
    input      [3:0] in_1,
    input      [3:0] in_2,
    input      [3:0] in_3,
    input      [3:0] in_4,
    input      [3:0] in_5,
    input      [3:0] in_6,
    input      [3:0] in_7,
    output reg [3:0] mux_out
);

    always @(*) begin
        case (sel)
            3'b000: mux_out = in_0;
            3'b001: mux_out = in_1;
            3'b010: mux_out = in_2;
            3'b011: mux_out = in_3;
            3'b100: mux_out = in_4;
            3'b101: mux_out = in_5;
            3'b110: mux_out = in_6;
            3'b111: mux_out = in_7;
        endcase
    end

endmodule

module mux_4x1 (
    input  [1:0] sel,
    input  [3:0] digit_1,
    input  [3:0] digit_10,
    input  [3:0] digit_100,
    input  [3:0] digit_1000,
    output [3:0] mux_out
);

    assign mux_out = (sel == 2'b00) ? digit_1 :  
                     (sel == 2'b01) ? digit_10 : 
                     (sel == 2'b10) ? digit_100 :
                     (sel == 2'b11) ? digit_1000 : 4'b1111;

endmodule

module bcd (
    input      [3:0] bcd_in,
    output reg [7:0] bcd_out
);

    always @(bcd_in) begin
        case (bcd_in)
            4'b0000: bcd_out = 8'hc0;  // 0
            4'b0001: bcd_out = 8'hf9;  // 1
            4'b0010: bcd_out = 8'ha4;  // 2
            4'b0011: bcd_out = 8'hb0;  // 3
            4'b0100: bcd_out = 8'h99;  // 4
            4'b0101: bcd_out = 8'h92;  // 5
            4'b0110: bcd_out = 8'h82;  // 6
            4'b0111: bcd_out = 8'hf8;  // 7
            4'b1000: bcd_out = 8'h80;  // 8
            4'b1001: bcd_out = 8'h90;  // 9
            4'b1010: bcd_out = 8'hAF;  // 'r' (error)
            4'b1011: bcd_out = 8'h83;  // b
            4'b1100: bcd_out = 8'h7F;  // dot display on
            4'b1101: bcd_out = 8'ha1;  // d
            4'b1110: bcd_out = 8'h86;  // 'e' (error)
            4'b1111: bcd_out = 8'hFF;  // ' '(all off) / dot display off
            default: bcd_out = 8'hFF;
        endcase
    end

endmodule
