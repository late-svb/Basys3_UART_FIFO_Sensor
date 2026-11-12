`timescale 1ns / 1ps

module dht11 (
    input         clk,
    input         reset,
    input         start,
    output [15:0] humidity,
    output [15:0] temperature,
    output        done,
    output        valid,
    inout         dht11_io
);

    wire w_tick_us;
    wire w_posedge_tick;
    wire w_negedge_tick;
    wire w_io_control;

    assign dht11_io = (w_io_control) ? 1'b0 : 1'bz;  // 1 : out, 0 : in

    dht11_tick_us U_DHT11_TICK_US (  // 1MHz(us) tick gen
        .clk  (clk),
        .reset(reset),
        .tick (w_tick_us)
    );

    edge_detector U_EDGE_DETECTOR (  // detect posedge / negedge
        .clk         (clk),
        .reset       (reset),
        .d_in        (dht11_io),        // input from dht11
        .posedge_tick(w_posedge_tick),
        .negedge_tick(w_negedge_tick)
    );

    dht11_control_unit U_DHT11_CONTROL_UNIT (  // FSM
        .clk         (clk),
        .reset       (reset),
        .start       (start),
        .tick_us     (w_tick_us),
        .posedge_tick(w_posedge_tick),
        .negedge_tick(w_negedge_tick),
        .io_control  (w_io_control),
        .humidity    (humidity),
        .temperature (temperature),
        .done        (done),
        .valid       (valid)
    );

endmodule

module dht11_tick_us (
    input      clk,
    input      reset,
    output reg tick
);

    reg [$clog2(100)-1:0] counter_reg;

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            counter_reg <= 0;
            tick        <= 1'b0;
        end else begin
            if (counter_reg == (100 - 1)) begin
                counter_reg <= 0;
                tick        <= 1'b1;
            end else begin
                counter_reg <= counter_reg + 1;
                tick        <= 1'b0;
            end
        end
    end
    
endmodule

module edge_detector (
    input  clk,
    input  reset,
    input  d_in,
    output posedge_tick,
    output negedge_tick
);

    reg [7:0] q_reg;

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            q_reg <= 8'b1111_1111;
        end else begin
            q_reg <= {q_reg[6:0], d_in};
        end
    end

    assign posedge_tick = (q_reg == 8'b0000_1111);
    assign negedge_tick = (q_reg == 8'b1111_0000);

endmodule

module dht11_control_unit (
    input             clk,
    input             reset,
    input             start,
    input             tick_us,
    input             posedge_tick,
    input             negedge_tick,
    output reg        io_control,
    output     [15:0] humidity,
    output     [15:0] temperature,
    output reg        done,
    output reg        valid
);

    localparam [2:0] 
        IDLE      = 3'd0, 
        START     = 3'd1, 
        WAIT      = 3'd2, 
        SYNC_LOW  = 3'd3, 
        SYNC_HIGH = 3'd4, 
        DATA      = 3'd5, 
        STOP      = 3'd6;

    reg [2:0] c_state, n_state;

    reg [$clog2(19000)-1:0] tick_count_reg, tick_count_next;  // start 19ms
    reg [$clog2(40)-1:0] i_reg, i_next;  // 40 cycle
    reg [39:0] data_reg, data_next;  // 40 bit
    reg [15:0] humidity_reg, humidity_next;  // 16 bit
    reg [15:0] temperature_reg, temperature_next;  // 16 bit
    reg done_reg, done_next;
    reg valid_reg, valid_next;

    // state register
    always @(posedge clk, posedge reset) begin
        if (reset) begin
            c_state         <= IDLE;
            tick_count_reg  <= 0;
            i_reg           <= 0;
            data_reg        <= 0;
            humidity_reg    <= 0;
            temperature_reg <= 0;
            done_reg        <= 1'b0;
            valid_reg       <= 1'b0;
        end else begin
            c_state         <= n_state;
            tick_count_reg  <= tick_count_next;
            i_reg           <= i_next;
            data_reg        <= data_next;
            humidity_reg    <= humidity_next;
            temperature_reg <= temperature_next;
            done_reg        <= done_next;
            valid_reg       <= valid_next;
        end
    end

    // next CL
    always @(*) begin
        n_state          = c_state;
        tick_count_next  = tick_count_reg;
        i_next           = i_reg;
        data_next        = data_reg;
        humidity_next    = humidity_reg;
        temperature_next = temperature_reg;
        done_next        = 1'b0;
        valid_next       = valid_reg;
        io_control       = 1'b0;  // 0 : in (all 0 except START)

        if (tick_us) begin
            tick_count_next = tick_count_reg + 1;
        end

        case (c_state)
            IDLE: begin
                tick_count_next = 0;
                i_next          = 0;
                if (start) n_state = START;
            end
            START: begin
                io_control = 1'b1;  // 1 : out
                if (tick_count_reg >= 19000) begin
                    tick_count_next = 0;
                    n_state         = WAIT;
                end
            end
            WAIT: begin
                if (negedge_tick) begin
                    tick_count_next = 0;
                    n_state         = SYNC_LOW;
                end else if (tick_count_reg >= 100) begin
                    n_state = IDLE;
                end
            end
            SYNC_LOW: begin
                if (posedge_tick) begin
                    tick_count_next = 0;
                    n_state         = SYNC_HIGH;
                end else if (tick_count_reg >= 150) begin
                    n_state = IDLE;
                end
            end
            SYNC_HIGH: begin
                if (negedge_tick) begin
                    tick_count_next = 0;
                    i_next          = 0;
                    data_next       = 0;
                    n_state         = DATA;
                end else if (tick_count_reg >= 150) begin
                    n_state = IDLE;
                end
            end
            DATA: begin
                if (posedge_tick) begin
                    tick_count_next = 0;
                end else if (negedge_tick) begin
                    tick_count_next = 0;
                    if (tick_count_reg >= 50) begin
                        data_next = {data_reg[38:0], 1'b1};
                    end else begin
                        data_next = {data_reg[38:0], 1'b0};
                    end
                    if (i_reg == (40 - 1)) begin
                        n_state = STOP;
                    end else begin
                        i_next = i_reg + 1;
                    end
                end else if (tick_count_reg >= 100) begin
                    n_state = IDLE;
                end
            end
            STOP: begin
                done_next = 1'b1;
                if (data_reg[7:0] == (data_reg[39:32] + data_reg[31:24] + data_reg[23:16] + data_reg[15:8])) begin
                    valid_next       = 1'b1;
                    humidity_next    = data_reg[39:24];
                    temperature_next = data_reg[23:8];
                end else begin
                    valid_next = 1'b0;
                end
                n_state = IDLE;
            end
            default: n_state = IDLE;
        endcase
    end

    // output CL
    assign humidity    = humidity_reg;
    assign temperature = temperature_reg;

    always @(*) begin
        done  = done_reg;
        valid = valid_reg;
    end

endmodule

