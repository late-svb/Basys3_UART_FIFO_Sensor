`timescale 1ns / 1ps

module tb_master_control_unit ();
    reg        clk;
    reg        reset;

    reg        i_cmd_get_sw;
    reg        i_cmd_get_w;
    reg        i_cmd_get_sr04;
    reg        i_cmd_get_dht11;

    reg        i_sr04_done;
    reg        i_dht11_done;
    reg        i_sender_done;

    wire       o_sr04_start;
    wire       o_dht11_start;
    wire       o_sender_start;
    wire [1:0] o_sender_mode;

    reg  [3:0] sw;
    reg        i_btn_L_pulse;
    reg        i_btn_U_pulse;
    reg        i_btn_R_pulse;
    reg        i_btn_D_pulse;

    wire [1:0] o_fnd_mux_sel;
    wire       o_watch_btn_L;
    wire       o_watch_btn_U;
    wire       o_watch_btn_R;
    wire       o_watch_btn_D;
    wire       o_sw_btn_L;
    wire       o_sw_btn_U;
    wire       o_sw_btn_R;
    wire       o_sw_btn_D;

    master_control_unit dut (
        .clk            (clk),
        .reset          (reset),
        .i_cmd_get_sw   (i_cmd_get_sw),
        .i_cmd_get_w    (i_cmd_get_w),
        .i_cmd_get_sr04 (i_cmd_get_sr04),
        .i_cmd_get_dht11(i_cmd_get_dht11),
        .i_sr04_done    (i_sr04_done),
        .i_dht11_done   (i_dht11_done),
        .i_sender_done  (i_sender_done),
        .o_sr04_start   (o_sr04_start),
        .o_dht11_start  (o_dht11_start),
        .o_sender_start (o_sender_start),
        .o_sender_mode  (o_sender_mode),
        .sw             (sw),
        .i_btn_L_pulse  (i_btn_L_pulse),
        .i_btn_U_pulse  (i_btn_U_pulse),
        .i_btn_R_pulse  (i_btn_R_pulse),
        .i_btn_D_pulse  (i_btn_D_pulse),
        .o_fnd_mux_sel  (o_fnd_mux_sel),
        .o_watch_btn_L  (o_watch_btn_L),
        .o_watch_btn_U  (o_watch_btn_U),
        .o_watch_btn_R  (o_watch_btn_R),
        .o_watch_btn_D  (o_watch_btn_D),
        .o_sw_btn_L     (o_sw_btn_L),
        .o_sw_btn_U     (o_sw_btn_U),
        .o_sw_btn_R     (o_sw_btn_R),
        .o_sw_btn_D     (o_sw_btn_D)
    );

    always #5 clk = ~clk;

    initial begin
        clk = 0;
        reset = 1;
        i_cmd_get_sw = 0;
        i_cmd_get_w = 0;
        i_cmd_get_sr04 = 0;
        i_cmd_get_dht11 = 0;
        i_sr04_done = 0;
        i_dht11_done = 0;
        i_sender_done = 0;
        sw = 4'b0000;
        i_btn_L_pulse = 0;
        i_btn_U_pulse = 0;
        i_btn_R_pulse = 0;
        i_btn_D_pulse = 0;

        #10;
        reset = 0;
        #15;

        i_btn_L_pulse = 1;
        #10;
        i_btn_L_pulse = 0;
        i_btn_U_pulse = 1;
        #10;
        i_btn_U_pulse = 0;
        i_btn_R_pulse = 1;
        #10;
        i_btn_R_pulse = 0;
        i_btn_D_pulse = 1;
        #10;
        i_btn_D_pulse = 0;
        #10;

        sw = 4'b0001;
        #10;

        i_btn_L_pulse = 1;
        #10;
        i_btn_L_pulse = 0;
        i_btn_U_pulse = 1;
        #10;
        i_btn_U_pulse = 0;
        i_btn_R_pulse = 1;
        #10;
        i_btn_R_pulse = 0;
        i_btn_D_pulse = 1;
        #10;
        i_btn_D_pulse = 0;
        #10;

        sw = 4'b0000;
        #10;

        i_cmd_get_sw = 1;
        @(posedge o_sender_start);
        #10;
        i_cmd_get_sw = 0;

        #50;
        i_sender_done = 1;
        #20;
        i_sender_done = 0;
        #100;

        i_cmd_get_w = 1;
        @(posedge o_sender_start);
        #10;
        i_cmd_get_w = 0;

        #50;
        i_sender_done = 1;
        #20;
        i_sender_done = 0;
        #100;

        i_cmd_get_sr04 = 1;
        @(posedge o_sr04_start);
        #10;
        i_cmd_get_sr04 = 0;

        #200; // echo delay
        i_sr04_done = 1;
        @(posedge o_sender_start);
        #10;
        i_sr04_done = 0;

        #150;
        i_sender_done = 1;
        #20;
        i_sender_done = 0;
        #100;

        i_cmd_get_dht11 = 1;
        @(posedge o_dht11_start);
        #10;
        i_cmd_get_dht11 = 0;

        #300; // echo delay
        i_dht11_done = 1;
        @(posedge o_sender_start);
        #10;
        i_dht11_done = 0;

        #150;
        i_sender_done = 1;
        #20;
        i_sender_done = 0;
        #100;

        $stop;
    end

endmodule
