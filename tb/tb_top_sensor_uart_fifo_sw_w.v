`timescale 1ns / 1ps

module tb_top_sensor_uart_fifo_sw_w ();

    reg        clk;
    reg        reset;
    reg  [3:0] sw;
    reg        btn_L, btn_U, btn_R, btn_D;

    reg        sr04_echo;
    wire       sr04_trigger;

    wire       dht11_io;
    reg        rx;
    wire       tx;

    wire [ 3:0] fnd_com;
    wire [ 7:0] fnd_data;
    wire [15:0] led;

    reg  dht11_sensor_io;
    reg  dht11_sensor_io_control;
    assign dht11_io = (dht11_sensor_io_control) ? dht11_sensor_io : 1'bz;
    pullup (dht11_io);

    parameter BAUD_TICK = 104166; // 10ns x 10416.6 = 1ns x 104166

    reg [7:0] send_data;
    reg [7:0] receive_data;

    top_sensor_uart_fifo_sw_w dut (
        .clk         (clk),
        .reset       (reset),
        .sw          (sw),
        .btn_L       (btn_L),
        .btn_U       (btn_U),
        .btn_R       (btn_R),
        .btn_D       (btn_D),
        .sr04_echo   (sr04_echo),
        .sr04_trigger(sr04_trigger),
        .dht11_io    (dht11_io),
        .rx          (rx),
        .tx          (tx),
        .fnd_com     (fnd_com),
        .fnd_data    (fnd_data),
        .led         (led)
    );

    always #5 clk = ~clk;

    task SENDER_FOR_UART_RX(input [7:0] data_byte);
        integer idx;
        begin
            send_data = data_byte;
            rx = 0; // Start Bit
            #(BAUD_TICK);
            for (idx = 0; idx < 8; idx = idx + 1) begin
                rx = send_data[idx]; // LSB First Data Bits
                #(BAUD_TICK);
            end
            rx = 1; // Stop Bit
            #(BAUD_TICK);
        end
    endtask

    task RECEIVER(output [7:0] out_byte);
        integer jdx;
        begin
            wait (~tx); // Start Bit
            #(BAUD_TICK / 2); // middle sampling
            for (jdx = 0; jdx < 8; jdx = jdx + 1) begin
                #(BAUD_TICK);
                receive_data[jdx] = tx;
            end
            #(BAUD_TICK);
            out_byte = receive_data;
        end
    endtask

    task RECEIVE_STRING(input integer len);
        integer k;
        reg [7:0] ch;
        begin
            $write("      [UART TX Received] : ");
            for (k = 0; k < len; k = k + 1) begin
                RECEIVER(ch);
                $write("%c", ch);
            end
        end
    endtask

    task SIM_SR04_ECHO(input integer dist_cm);
        begin
            wait (sr04_trigger == 1'b1);
            wait (sr04_trigger == 1'b0);
            #100_000; // 100us
            sr04_echo = 1'b1;
            #(dist_cm * 58_000); // 58us per 1cm
            sr04_echo = 1'b0;
        end
    endtask

    task SIM_DHT11_RESPONSE(input [7:0] humi, input [7:0] temp);
        reg [39:0] sensor_data;
        reg [7:0]  checksum;
        integer b;
        begin
            checksum = humi + 8'h00 + temp + 8'h00;
            sensor_data = {humi, 8'h00, temp, 8'h00, checksum};

            wait (dht11_io == 1'b0);
            wait (dht11_io == 1'b1);
            #30_000; // 30us

            dht11_sensor_io_control = 1'b1;
            dht11_sensor_io = 1'b0;
            #80_000;
            dht11_sensor_io = 1'b1;
            #80_000;

            for (b = 0; b < 40; b = b + 1) begin
                dht11_sensor_io = 1'b0;
                #50_000; // start Low 50us
                dht11_sensor_io = 1'b1;
                if (sensor_data[39 - b] == 1'b1) begin
                    #70_000; // '1' : 70us
                end else begin
                    #27_000; // '0' : 27us
                end
            end

            dht11_sensor_io = 1'b0;
            #50_000;
            dht11_sensor_io_control = 1'b0;
        end
    endtask

    initial begin
        clk = 0;
        reset = 1;
        sw = 4'b0000;
        btn_L = 0; btn_U = 0; btn_R = 0; btn_D = 0;
        sr04_echo = 0;
        rx = 1;
        dht11_sensor_io = 1;
        dht11_sensor_io_control = 0;

        #200_000;
        reset = 0;
        #1_000_000;

        sw = 4'b0000; // led[0] on check
        #1_000_000;

        btn_L = 1; #10_000_000; btn_L = 0;
        #30_000_000; // delay

        sw = 4'b0100;
        #10_000_000;
        sw = 4'b0000; // restore
        #10_000_000;

        btn_L = 1; #10_000_000; btn_L = 0;
        #2_000_000;

        fork
            begin
                SENDER_FOR_UART_RX(8'h30); // '0'
            end
            begin
                RECEIVE_STRING(18); // 18byte rx
            end
        join
        #(BAUD_TICK * 50);

        SENDER_FOR_UART_RX(8'h72); // 'r' -> UART Run
        #20_000_000;
        SENDER_FOR_UART_RX(8'h73); // 's' -> UART Stop
        #5_000_000;

        sw = 4'b0001; // led[1] on check
        #10_000_000;

        fork
            begin
                SENDER_FOR_UART_RX(8'h31); // '1'
            end
            begin
                RECEIVE_STRING(17); // 17byte rx
            end
        join
        #(BAUD_TICK * 50);

        SENDER_FOR_UART_RX(8'h45); // 'E' (edit + led[15] on check)
        #5_000_000;
        SENDER_FOR_UART_RX(8'h48); // 'H' (hour up
        #5_000_000;
        SENDER_FOR_UART_RX(8'h52); // 'R' (run)
        #10_000_000;

        sw = 4'b0010; // led[2] on check
        #2_000_000;

        fork
            begin
                btn_U = 1; #10_000_000; btn_U = 0;
            end
            begin
                SIM_SR04_ECHO(150);
            end
        join
        #70_000_000;

        fork
            begin
                SENDER_FOR_UART_RX(8'h32); // '2'
            end
            begin
                SIM_SR04_ECHO(80);
                RECEIVE_STRING(13); // [SR04] 80cm\r\n (13byte)
            end
        join
        #(BAUD_TICK * 50);

        sw = 4'b0011; // led[3] on check
        #2_000_000;

        fork
            begin
                btn_U = 1; #10_000_000; btn_U = 0;
            end
            begin
                SIM_DHT11_RESPONSE(8'd55, 8'd24);
            end
        join
        #30_000_000;

        fork
            begin
                SENDER_FOR_UART_RX(8'h33); // '3'
            end
            begin
                SIM_DHT11_RESPONSE(8'd60, 8'd26);
                RECEIVE_STRING(18); // [DHT11] 26C, 60%\r\n (18byte)
            end
        join
        #(BAUD_TICK * 100);

        sw = 4'b0010; // SR04 
        #2_000_000;
        btn_L = 1; #10_000_000; btn_L = 0; // no change when btn L pushed
        #5_000_000;

        $stop;
    end

endmodule