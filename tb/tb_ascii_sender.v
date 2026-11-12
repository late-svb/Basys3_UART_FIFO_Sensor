`timescale 1ns / 1ps

module tb_ascii_sender ();
    reg        clk;
    reg        reset;
    reg        i_send_start;
    reg  [1:0] i_send_mode;
    wire       o_send_done;

    reg        i_fifo_full;
    wire       o_tx_push;
    wire [7:0] o_tx_data;

    reg  [4:0] i_w_hour;
    reg  [5:0] i_w_min;
    reg  [5:0] i_w_sec;
    reg  [6:0] i_w_msec;

    reg  [4:0] i_sw_hour;
    reg  [5:0] i_sw_min;
    reg  [5:0] i_sw_sec;
    reg  [6:0] i_sw_msec;

    reg  [8:0] i_distance;
    reg  [7:0] i_dht11_temp;
    reg  [7:0] i_dht11_humi;

    ascii_sender dut (
        .clk         (clk),
        .reset       (reset),
        .i_send_start(i_send_start),
        .i_send_mode (i_send_mode),
        .o_send_done (o_send_done),
        .i_fifo_full (i_fifo_full),
        .o_tx_push   (o_tx_push),
        .o_tx_data   (o_tx_data),
        .i_w_hour    (i_w_hour),
        .i_w_min     (i_w_min),
        .i_w_sec     (i_w_sec),
        .i_w_msec    (i_w_msec),
        .i_sw_hour   (i_sw_hour),
        .i_sw_min    (i_sw_min),
        .i_sw_sec    (i_sw_sec),
        .i_sw_msec   (i_sw_msec),
        .i_distance  (i_distance),
        .i_dht11_temp(i_dht11_temp),
        .i_dht11_humi(i_dht11_humi)
    );

    always #5 clk = ~clk;

    task TRIGGER_AND_PRINT(input [1:0] mode_val, input [127:0] test_name);
        begin
            i_send_mode = mode_val;
            @(posedge clk);
            i_send_start = 1;
            @(posedge clk);
            i_send_start = 0;

            $write("\n[%0t] %0s test result: ", $time, test_name);
            while (!o_send_done) begin
                @(posedge clk);
                if (o_tx_push && !i_fifo_full) begin
                    $write("%c", o_tx_data);
                end
            end
            #50;
        end
    endtask

    initial begin
        clk = 0; reset = 1;
        i_send_start = 0; i_send_mode = 0; i_fifo_full = 0;
        
        i_w_hour = 12; i_w_min = 34; i_w_sec = 56; i_w_msec = 78;
        i_sw_hour = 1; i_sw_min = 23; i_sw_sec = 45; i_sw_msec = 67;
        i_distance = 123;
        i_dht11_temp = 24; i_dht11_humi = 55;

        #20; reset = 0; #50;

        TRIGGER_AND_PRINT(2'b00, "Stopwatch mode");

        TRIGGER_AND_PRINT(2'b01, "Watch mode");

        TRIGGER_AND_PRINT(2'b10, "SR04(3digit)");

        i_distance = 5;
        TRIGGER_AND_PRINT(2'b10, "SR04(1digit)");

        i_distance = 511;
        TRIGGER_AND_PRINT(2'b10, "SR04(Err)");

        TRIGGER_AND_PRINT(2'b11, "DHT11 mode");

        $stop;
    end

endmodule