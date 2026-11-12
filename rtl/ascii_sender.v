`timescale 1ns / 1ps

module ascii_sender (
    input            clk,
    input            reset,
    input            i_send_start,
    input      [1:0] i_send_mode,
    output reg       o_send_done,

    input            i_fifo_full,
    output reg       o_tx_push,
    output reg [7:0] o_tx_data,

    input [4:0] i_w_hour,
    input [5:0] i_w_min,
    input [5:0] i_w_sec,
    input [6:0] i_w_msec,

    input [4:0] i_sw_hour,
    input [5:0] i_sw_min,
    input [5:0] i_sw_sec,
    input [6:0] i_sw_msec,

    input [8:0] i_distance,
    input [7:0] i_dht11_temp,
    input [7:0] i_dht11_humi
);

    localparam IDLE = 0, SEND = 1, DONE = 2;

    reg  [  1:0] c_state;
    reg  [143:0] tx_buffer; // max 8bit * 18 = 144bit
    reg  [  4:0] send_cnt;
    reg  [  4:0] total_len;

    wire [  6:0] t_msec = (i_send_mode == 2'b01) ? i_w_msec : i_sw_msec;
    wire [  5:0] t_sec = (i_send_mode == 2'b01) ? i_w_sec : i_sw_sec;
    wire [  5:0] t_min = (i_send_mode == 2'b01) ? i_w_min : i_sw_min;
    wire [  4:0] t_hour = (i_send_mode == 2'b01) ? i_w_hour : i_sw_hour;

    wire [7:0] h10, h1, m10, m1, s10, s1, ms10, ms1;
    wire [7:0] sr04_100, sr04_10, sr04_1;
    wire [7:0] dht_temp10, dht_temp1, dht_humi10, dht_humi1;

    ascii_digit_splitter_time U_DIGIT_SP_TIME (
        .hour(t_hour), .min(t_min), .sec(t_sec), .msec(t_msec),
        .h10 (h10), .h1(h1), .m10 (m10),  .m1  (m1),
        .s10 (s10), .s1(s1), .ms10(ms10), .ms1 (ms1)
    );

    ascii_digit_splitter_sensor U_DIGIT_SP_SENSOR (
        .sr04_data  (i_distance),
        .dht11_temp (i_dht11_temp),
        .dht11_humi (i_dht11_humi),
        .sr04_100   (sr04_100),
        .sr04_10    (sr04_10),
        .sr04_1     (sr04_1),
        .dht_temp10 (dht_temp10),
        .dht_temp1  (dht_temp1),
        .dht_humi10 (dht_humi10),
        .dht_humi1  (dht_humi1)
    );

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            c_state     <= IDLE;
            o_tx_data   <= 8'h00;
            o_tx_push   <= 0;
            o_send_done <= 0;
            tx_buffer   <= 144'd0;
            send_cnt    <= 0;
            total_len   <= 0;
        end else begin
            o_tx_push   <= 0;
            o_send_done <= 0;

            case (c_state)
                IDLE: begin
                    if (i_send_start) begin
                        if (i_send_mode == 2'b00) begin
                            // [SW] HH:MM:SS.ms\r\n (18byte)
                            tx_buffer[143:0] <= {"[SW] ", h10, h1, ":", m10, m1, ":", s10, s1, ".", ms10, ms1, "\r\n"};
                            total_len <= 18;
                        end else if (i_send_mode == 2'b01) begin
                            // [W] HH:MM:SS.ms\r\n (17byte)
                            tx_buffer[143:8] <= {"[W] ", h10, h1, ":", m10, m1, ":", s10, s1, ".", ms10, ms1, "\r\n"};
                            total_len <= 17;
                        end else if (i_send_mode == 2'b10) begin
                            // [SR04] 123 cm\r\n (15byte)
                            if (i_distance == 9'd511) begin // Err
                                tx_buffer[143:48] <= {"[SR04] Err\r\n"};
                                total_len <= 12;
                            end else if (i_distance >= 100) begin // 3 digit
                                tx_buffer[143:32] <= {"[SR04] ", sr04_100, sr04_10, sr04_1, "cm\r\n"};
                                total_len <= 14;
                            end else if (i_distance >= 10) begin // 2 digit
                                tx_buffer[143:40] <= {"[SR04] ", sr04_10, sr04_1, "cm\r\n"};
                                total_len <= 13;
                            end else begin // 1 digit
                                tx_buffer[143:48] <= {"[SR04] ", sr04_1, "cm\r\n"};
                                total_len <= 12;
                            end
                        end else if (i_send_mode == 2'b11) begin
                            // [DHT11] 25C, 50%\r\n (18byte)
                            tx_buffer[143:0] <= {"[DHT11] ", dht_temp10, dht_temp1, "C, ", dht_humi10, dht_humi1, "%\r\n"};
                            total_len <= 18;
                        end
                        send_cnt <= 0;
                        c_state  <= SEND;
                    end
                end
                SEND: begin
                    if (!i_fifo_full) begin
                        o_tx_data <= tx_buffer[143:136];
                        o_tx_push <= 1;
                        tx_buffer <= {tx_buffer[135:0], 8'h00};

                        if (send_cnt == total_len - 1) begin
                            c_state <= DONE;
                        end else begin
                            send_cnt <= send_cnt + 1;
                        end
                    end
                end
                DONE: begin
                    o_send_done <= 1;
                    c_state <= IDLE;
                end
            endcase
        end
    end

endmodule

module ascii_digit_splitter_time (
    input  [4:0] hour,
    input  [5:0] min,
    input  [5:0] sec,
    input  [6:0] msec,
    output [7:0] h10, h1, m10, m1, s10, s1, ms10, ms1
);
    assign h10  = (hour / 10) + 8'h30;
    assign h1   = (hour % 10) + 8'h30;
    assign m10  = (min / 10) + 8'h30;
    assign m1   = (min % 10) + 8'h30;
    assign s10  = (sec / 10) + 8'h30;
    assign s1   = (sec % 10) + 8'h30;
    assign ms10 = (msec / 10) + 8'h30;
    assign ms1  = (msec % 10) + 8'h30;

endmodule

module ascii_digit_splitter_sensor (
    input  [8:0] sr04_data,
    input  [7:0] dht11_temp,
    input  [7:0] dht11_humi,
    output [7:0] sr04_100, sr04_10, sr04_1,
    output [7:0] dht_temp10, dht_temp1, dht_humi10, dht_humi1
);

    assign sr04_100   = (sr04_data / 100) % 10 + 8'h30;
    assign sr04_10    = (sr04_data / 10) % 10 + 8'h30;
    assign sr04_1     = (sr04_data % 10) + 8'h30;

    assign dht_temp10 = (dht11_temp / 10) % 10 + 8'h30;
    assign dht_temp1  = (dht11_temp % 10) + 8'h30;
    assign dht_humi10 = (dht11_humi / 10) % 10 + 8'h30;
    assign dht_humi1  = (dht11_humi % 10) + 8'h30;

endmodule
