`timescale 1ns / 1ps

module ascii_decoder (
    input            rx_done,
    input      [7:0] rx_data,
    output reg       o_uart_run,
    output reg       o_uart_stop,
    output reg       o_uart_clear,
    output reg       o_uart_mode,
    output reg       o_uart_record,
    output reg       o_uart_RUN,
    output reg       o_uart_EDIT,
    output reg       o_uart_H_UP,
    output reg       o_uart_M_UP,
    output reg       o_uart_S_UP
);

    always @(*) begin
        o_uart_run    = 1'b0;
        o_uart_stop   = 1'b0;
        o_uart_clear  = 1'b0;
        o_uart_mode   = 1'b0;
        o_uart_record = 1'b0;
        o_uart_RUN    = 1'b0;
        o_uart_EDIT   = 1'b0;
        o_uart_H_UP   = 1'b0;
        o_uart_M_UP   = 1'b0;
        o_uart_S_UP   = 1'b0;

        if (rx_done) begin
            case (rx_data)
                8'h72: o_uart_run = 1'b1;
                8'h73: o_uart_stop = 1'b1;
                8'h63: o_uart_clear = 1'b1;
                8'h6D: o_uart_mode = 1'b1;
                8'h64: o_uart_record = 1'b1;
                8'h52: o_uart_RUN = 1'b1;
                8'h45: o_uart_EDIT = 1'b1;
                8'h48: o_uart_H_UP = 1'b1;
                8'h4D: o_uart_M_UP = 1'b1;
                8'h53: o_uart_S_UP = 1'b1;
            endcase
        end
    end

endmodule

