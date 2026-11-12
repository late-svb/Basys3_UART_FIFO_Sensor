`timescale 1ns / 1ps

module baud_tick_gen (
    input  clk,
    input  reset,
    output o_baud_tick
);
    // 9600bps baud tick gen
    // tick count = input freq / baud tick freq

    parameter F_COUNT = (100_000_000 / (9_600 * 16));
    reg  [$clog2(F_COUNT)-1:0] counter_reg;
    wire [$clog2(F_COUNT)-1:0] counter_next;

    // counter_reg SL
    always @(posedge clk, posedge reset) begin
        if (reset) begin
            counter_reg <= 0;
        end else begin
            counter_reg <= counter_next;
        end
    end

    // next CL
    assign counter_next = (counter_reg == (F_COUNT - 1)) ? 0 : counter_reg + 1;

    // output CL
    assign o_baud_tick  = (counter_reg == (F_COUNT - 1)) ? 1 : 0;

endmodule
