`timescale 1ns / 1ps

module top_sensor_uart_fifo_sw_w (
    input clk,
    input reset,

    input [3:0] sw,
    input       btn_L,
    input       btn_U,
    input       btn_R,
    input       btn_D,

    input  sr04_echo,
    output sr04_trigger,
    inout  dht11_io,

    input  rx,
    output tx,

    output [ 3:0] fnd_com,
    output [ 7:0] fnd_data,
    output [15:0] led
);

    wire w_btn_L_pulse, w_btn_U_pulse, w_btn_R_pulse, w_btn_D_pulse;

    wire [7:0] w_rx_data;
    wire       w_rx_done;
    wire w_uart_run, w_uart_stop, w_uart_clear, w_uart_mode, w_uart_record;
    wire w_uart_RUN, w_uart_EDIT, w_uart_H_UP, w_uart_M_UP, w_uart_S_UP;
    wire w_sw_mode, w_w_edit_mode;

    wire w_cmd_get_sw = w_rx_done && (w_rx_data == 8'h30);  // '0'
    wire w_cmd_get_w = w_rx_done && (w_rx_data == 8'h31);  // '1'
    wire w_cmd_get_sr04 = w_rx_done && (w_rx_data == 8'h32);  // '2'
    wire w_cmd_get_dht11 = w_rx_done && (w_rx_data == 8'h33);  // '3'

    wire w_sr04_start, w_dht11_start, w_sender_start;
    wire [1:0] w_sender_mode;
    wire w_sr04_done, w_dht11_done, w_sender_done;
    wire [1:0] w_fnd_mux_sel;
    wire w_w_btn_L, w_w_btn_U, w_w_btn_R, w_w_btn_D;
    wire w_sw_btn_L, w_sw_btn_U, w_sw_btn_R, w_sw_btn_D;

    wire [8:0] w_sr04_dist;
    wire [15:0] w_dht11_humi, w_dht11_temp;
    wire w_dht11_valid;

    wire [6:0] w_sw_msec, w_w_msec;
    wire [5:0] w_sw_sec, w_w_sec;
    wire [5:0] w_sw_min, w_w_min;
    wire [4:0] w_sw_hour, w_w_hour;

    wire w_tx_push, w_fifo_full, w_fifo_empty;
    wire [7:0] w_tx_push_data, w_fifo_pop_data;
    wire w_tx_busy, w_tx_done, w_tx_start;

    btn_debounce U_BTN_L (
        .clk  (clk),
        .reset(reset),
        .i_btn(btn_L),
        .o_btn(w_btn_L_pulse)
    );
    btn_debounce U_BTN_U (
        .clk  (clk),
        .reset(reset),
        .i_btn(btn_U),
        .o_btn(w_btn_U_pulse)
    );
    btn_debounce U_BTN_R (
        .clk  (clk),
        .reset(reset),
        .i_btn(btn_R),
        .o_btn(w_btn_R_pulse)
    );
    btn_debounce U_BTN_D (
        .clk  (clk),
        .reset(reset),
        .i_btn(btn_D),
        .o_btn(w_btn_D_pulse)
    );

    uart U_UART (
        .clk     (clk),
        .reset   (reset),
        .tx_start(w_tx_start),
        .tx_data (w_fifo_pop_data),
        .rx      (rx),
        .rx_data (w_rx_data),
        .rx_done (w_rx_done),
        .tx_busy (w_tx_busy),
        .tx_done (w_tx_done),
        .tx      (tx)
    );

    ascii_decoder U_ASCII_DECODER (
        .rx_done      (w_rx_done),
        .rx_data      (w_rx_data),
        .o_uart_run   (w_uart_run),
        .o_uart_stop  (w_uart_stop),
        .o_uart_clear (w_uart_clear),
        .o_uart_mode  (w_uart_mode),
        .o_uart_record(w_uart_record),
        .o_uart_RUN   (w_uart_RUN),
        .o_uart_EDIT  (w_uart_EDIT),
        .o_uart_H_UP  (w_uart_H_UP),
        .o_uart_M_UP  (w_uart_M_UP),
        .o_uart_S_UP  (w_uart_S_UP)
    );

    master_control_unit U_MASTER_CU (
        .clk  (clk),
        .reset(reset),

        .i_cmd_get_sw   (w_cmd_get_sw),
        .i_cmd_get_w    (w_cmd_get_w),
        .i_cmd_get_sr04 (w_cmd_get_sr04),
        .i_cmd_get_dht11(w_cmd_get_dht11),

        .i_sr04_done   (w_sr04_done),
        .i_dht11_done  (w_dht11_done),
        .i_sender_done (w_sender_done),
        .o_sr04_start  (w_sr04_start),
        .o_dht11_start (w_dht11_start),
        .o_sender_start(w_sender_start),
        .o_sender_mode (w_sender_mode),

        .sw           (sw),
        .i_btn_L_pulse(w_btn_L_pulse),
        .i_btn_U_pulse(w_btn_U_pulse),
        .i_btn_R_pulse(w_btn_R_pulse),
        .i_btn_D_pulse(w_btn_D_pulse),
        .o_fnd_mux_sel(w_fnd_mux_sel),
        .o_watch_btn_L(w_w_btn_L),
        .o_watch_btn_U(w_w_btn_U),
        .o_watch_btn_R(w_w_btn_R),
        .o_watch_btn_D(w_w_btn_D),
        .o_sw_btn_L   (w_sw_btn_L),
        .o_sw_btn_U   (w_sw_btn_U),
        .o_sw_btn_R   (w_sw_btn_R),
        .o_sw_btn_D   (w_sw_btn_D)
    );

    stopwatch U_STOPWATCH (
        .clk             (clk),
        .reset           (reset),
        .i_run_stop_pulse(w_sw_btn_L),
        .i_mode_pulse    (w_sw_btn_U),
        .i_clear_pulse   (w_sw_btn_R),
        .i_record_pulse  (w_sw_btn_D),
        .i_uart_run      (w_uart_run),
        .i_uart_stop     (w_uart_stop),
        .i_uart_clear    (w_uart_clear),
        .i_uart_mode     (w_uart_mode),
        .i_uart_record   (w_uart_record),
        .sw              (sw[3]),
        .o_msec          (w_sw_msec),
        .o_sec           (w_sw_sec),
        .o_min           (w_sw_min),
        .o_hour          (w_sw_hour),
        .o_mode          (w_sw_mode)
    );

    watch U_WATCH (
        .clk         (clk),
        .reset       (reset),
        .i_h_up_pulse(w_w_btn_L),
        .i_m_up_pulse(w_w_btn_U),
        .i_s_up_pulse(w_w_btn_R),
        .i_opt_pulse (w_w_btn_D),
        .i_uart_RUN  (w_uart_RUN),
        .i_uart_EDIT (w_uart_EDIT),
        .i_uart_H_UP (w_uart_H_UP),
        .i_uart_M_UP (w_uart_M_UP),
        .i_uart_S_UP (w_uart_S_UP),
        .sw          ({sw[3], 2'b00}),
        .o_msec      (w_w_msec),
        .o_sec       (w_w_sec),
        .o_min       (w_w_min),
        .o_hour      (w_w_hour),
        .o_edit_mode (w_w_edit_mode)
    );

    wire w_manual_sr04_start  = (sw[1:0] == 2'b10) ? w_btn_U_pulse : 1'b0;
    wire w_manual_dht11_start = (sw[1:0] == 2'b11) ? w_btn_U_pulse : 1'b0;

    sr04 U_SR04 (
        .clk     (clk),
        .reset   (reset),
        .start   (w_sr04_start | w_manual_sr04_start),
        .echo    (sr04_echo),
        .trigger (sr04_trigger),
        .distance(w_sr04_dist),
        .done    (w_sr04_done)
    );

    dht11 U_DHT11 (
        .clk        (clk),
        .reset      (reset),
        .start      (w_dht11_start | w_manual_dht11_start),
        .humidity   (w_dht11_humi),
        .temperature(w_dht11_temp),
        .done       (w_dht11_done),
        .valid      (w_dht11_valid),
        .dht11_io   (dht11_io)
    );

    wire [13:0] w_dht11_display_val = w_dht11_humi[15:8] + (w_dht11_temp[15:8] * 100);

    ascii_sender U_ASCII_SENDER (
        .clk         (clk),
        .reset       (reset),
        .i_send_start(w_sender_start),
        .i_send_mode (w_sender_mode),
        .o_send_done (w_sender_done),

        .i_fifo_full(w_fifo_full),
        .o_tx_push  (w_tx_push),
        .o_tx_data  (w_tx_push_data),

        .i_w_hour    (w_w_hour),
        .i_w_min     (w_w_min),
        .i_w_sec     (w_w_sec),
        .i_w_msec    (w_w_msec),
        .i_sw_hour   (w_sw_hour),
        .i_sw_min    (w_sw_min),
        .i_sw_sec    (w_sw_sec),
        .i_sw_msec   (w_sw_msec),
        .i_distance  (w_sr04_dist),
        .i_dht11_temp(w_dht11_temp[15:8]),
        .i_dht11_humi(w_dht11_humi[15:8])
    );

    fifo #(
        .WIDTH(6)
    ) U_FIFO_TX (
        .clk  (clk),
        .reset(reset),
        .push (w_tx_push),
        .pop  (w_tx_start),
        .wdata(w_tx_push_data),
        .rdata(w_fifo_pop_data),
        .full (w_fifo_full),
        .empty(w_fifo_empty)
    );

    assign w_tx_start = ~w_fifo_empty & ~w_tx_busy;

    wire [6:0] fnd_msec = (w_fnd_mux_sel == 2'b01) ? w_w_msec : w_sw_msec;
    wire [5:0] fnd_sec = (w_fnd_mux_sel == 2'b01) ? w_w_sec : w_sw_sec;
    wire [5:0] fnd_min = (w_fnd_mux_sel == 2'b01) ? w_w_min : w_sw_min;
    wire [4:0] fnd_hour = (w_fnd_mux_sel == 2'b01) ? w_w_hour : w_sw_hour;

    fnd_controller U_FND_CONTROLLER (
        .clk         (clk),
        .reset       (reset),
        .msec        (fnd_msec),
        .sec         (fnd_sec),
        .min         (fnd_min),
        .hour        (fnd_hour),
        .display_mode(sw[2]),
        .sr04_dist   (w_sr04_dist),
        .dht11_data  (w_dht11_display_val),
        .main_mode   (sw[1:0]),
        .fnd_com     (fnd_com),
        .fnd_data    (fnd_data)
    );

    assign led[0] = (sw[1:0] == 2'b00);  // 00: Stopwatch
    assign led[1] = (sw[1:0] == 2'b01);  // 01: Watch
    assign led[2] = (sw[1:0] == 2'b10);  // 10: SR04
    assign led[3] = (sw[1:0] == 2'b11);  // 11: DHT11
    assign led[14:4] = 11'b0;
    assign led[15] = (sw[1:0] == 2'b00) ? w_sw_mode :
                     (sw[1:0] == 2'b01) ? w_w_edit_mode : 1'b0;

endmodule
