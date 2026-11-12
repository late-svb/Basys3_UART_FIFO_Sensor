`timescale 1ns / 1ps

module sr04 (
    input        clk,
    input        reset,
    input        start,
    input        echo,
    output       trigger,
    output [8:0] distance,
    output       done
);

    wire        w_tick_us;
    wire [15:0] w_count;
    wire        w_run_stop;
    wire        w_clear;
    wire        w_write;

    reg echo_d1, echo_d2;

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            echo_d1 <= 1'b0;
            echo_d2 <= 1'b0;
        end else begin
            echo_d1 <= echo;
            echo_d2 <= echo_d1;
        end
    end

    sr04_tick_us U_SR04_TICK_US (
        .clk     (clk),
        .reset   (reset),
        .run_stop(w_run_stop),
        .clear   (w_clear),
        .tick_us (w_tick_us)
    );

    counter U_COUNTER (
        .clk    (clk),
        .reset  (reset),
        .clear  (w_clear),
        .tick_us(w_tick_us),
        .count  (w_count)
    );

    distance U_DISTANCE (
        .clk         (clk),
        .reset       (reset),
        .write       (w_write),
        .count       (w_count),
        .distance_out(distance)
    );

    sr04_control_unit U_SR04_CONTROL_UNIT (
        .clk     (clk),
        .reset   (reset),
        .start   (start),
        .echo    (echo_d2),
        .count   (w_count),
        .trigger (trigger),
        .done    (done),
        .run_stop(w_run_stop),
        .clear   (w_clear),
        .write   (w_write)
    );

endmodule

module sr04_tick_us (
    input      clk,
    input      reset,
    input      run_stop,
    input      clear,
    output reg tick_us
);

    reg [$clog2(100)-1:0] counter_reg;

    always @(posedge clk, posedge reset) begin
        if (reset) begin
            counter_reg <= 0;
            tick_us     <= 1'b0;
        end else if (clear) begin
            counter_reg <= 0;
            tick_us     <= 1'b0;
        end else begin
            if (run_stop) begin
                if (counter_reg == (100 - 1)) begin
                    counter_reg <= 0;
                    tick_us <= 1'b1;
                end else begin
                    counter_reg <= counter_reg + 1;
                    tick_us <= 1'b0;
                end
            end else begin
                tick_us <= 1'b0;
            end
        end
    end

endmodule

module counter (
    input             clk,
    input             reset,
    input             clear,
    input             tick_us,
    output reg [15:0] count
);

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            count <= 16'd0;
        end else if (clear) begin
            count <= 16'd0;
        end else if (tick_us) begin
            count <= count + 1'b1;
        end
    end

endmodule

module distance (
    input             clk,
    input             reset,
    input             write,
    input      [15:0] count,
    output reg [ 8:0] distance_out
);

    wire [31:0] mul_result = count * 32'd1130;
    wire [15:0] calc_result = mul_result[31:16];

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            distance_out <= 9'd0;
        end else if (write) begin
            if (calc_result > 16'd511) begin
                distance_out <= 9'd511;
            end else begin
                distance_out <= calc_result[8:0];
            end
        end
    end

endmodule

module sr04_control_unit (
    input             clk,
    input             reset,
    input             start,
    input             echo,
    input      [15:0] count,
    output reg        trigger,
    output reg        done,
    output reg        run_stop,
    output reg        clear,
    output reg        write
);

    localparam [2:0] IDLE     = 3'd0,
                     TRIGGER  = 3'd1,
                     WAIT     = 3'd2,
                     ECHO     = 3'd3,
                     DISTANCE = 3'd4,
                     DELAY    = 3'd5;

    reg [2:0] c_state, n_state;

    // state register
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            c_state <= IDLE;
        end else begin
            c_state <= n_state;
        end
    end

    // next CL
    always @(*) begin
        n_state = c_state;
        case (c_state)
            IDLE: begin
                if (start) n_state = TRIGGER;
            end
            TRIGGER: begin
                if (count >= 16'd11) n_state = WAIT;
            end
            WAIT: begin
                if (echo) n_state = ECHO;
                else if (count >= 16'd36000) n_state = DISTANCE;
            end
            ECHO: begin
                if (!echo || count >= 16'd36000) n_state = DISTANCE;
            end
            DISTANCE: begin
                n_state = DELAY;
            end
            DELAY: begin
                if (count >= 16'd60000) n_state = IDLE;
            end
            default: n_state = IDLE;
        endcase
    end

    // output CL
    always @(*) begin
        trigger  = 1'b0;
        done     = 1'b0;
        run_stop = 1'b0;
        clear    = 1'b0;
        write    = 1'b0;

        case (c_state)
            IDLE: begin
                clear = 1'b1;
            end
            TRIGGER: begin
                trigger  = 1'b1;
                run_stop = 1'b1;
            end
            WAIT: begin
                run_stop = 1'b1;
                if (echo) clear = 1'b1;
            end
            ECHO: begin
                run_stop = 1'b1;
            end
            DISTANCE: begin
                write = 1'b1;
                done  = 1'b1;
            end
            DELAY: begin
                run_stop = 1'b1;
            end
        endcase
    end

endmodule
