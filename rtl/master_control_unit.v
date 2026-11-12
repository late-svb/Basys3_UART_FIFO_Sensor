`timescale 1ns / 1ps

module master_control_unit (
    input clk,
    input reset,

    input i_cmd_get_sw,
    input i_cmd_get_w,
    input i_cmd_get_sr04,
    input i_cmd_get_dht11,

    input i_sr04_done,
    input i_dht11_done,
    input i_sender_done,

    output reg       o_sr04_start,
    output reg       o_dht11_start,
    output reg       o_sender_start,
    output     [1:0] o_sender_mode,

    input [3:0] sw,
    input       i_btn_L_pulse,
    input       i_btn_U_pulse,
    input       i_btn_R_pulse,
    input       i_btn_D_pulse,

    output [1:0] o_fnd_mux_sel,
    output       o_watch_btn_L,
                 o_watch_btn_U,
                 o_watch_btn_R,
                 o_watch_btn_D,
    output       o_sw_btn_L,
                 o_sw_btn_U,
                 o_sw_btn_R,
                 o_sw_btn_D
);

    assign o_fnd_mux_sel = sw[1:0];

    assign o_sw_btn_L = (sw[1:0] == 2'b00) ? i_btn_L_pulse : 1'b0;
    assign o_sw_btn_U = (sw[1:0] == 2'b00) ? i_btn_U_pulse : 1'b0;
    assign o_sw_btn_R = (sw[1:0] == 2'b00) ? i_btn_R_pulse : 1'b0;
    assign o_sw_btn_D = (sw[1:0] == 2'b00) ? i_btn_D_pulse : 1'b0;

    assign o_watch_btn_L = (sw[1:0] == 2'b01) ? i_btn_L_pulse : 1'b0;
    assign o_watch_btn_U = (sw[1:0] == 2'b01) ? i_btn_U_pulse : 1'b0;
    assign o_watch_btn_R = (sw[1:0] == 2'b01) ? i_btn_R_pulse : 1'b0;
    assign o_watch_btn_D = (sw[1:0] == 2'b01) ? i_btn_D_pulse : 1'b0;

    localparam [2:0] 
        IDLE        = 3'd0,
        WAIT_SR04   = 3'd1,
        WAIT_DHT11  = 3'd2,
        SEND        = 3'd3,
        WAIT_SENDER = 3'd4;

    reg [2:0] c_state, n_state;
    reg [1:0] sender_mode_reg, sender_mode_next;

    assign o_sender_mode = sender_mode_reg;

    // state register
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            c_state         <= IDLE;
            sender_mode_reg <= 2'b00;
        end else begin
            c_state         <= n_state;
            sender_mode_reg <= sender_mode_next;
        end
    end

    // next & output CL
    always @(*) begin
        n_state          = c_state;
        sender_mode_next = sender_mode_reg;

        o_sr04_start     = 1'b0;
        o_dht11_start    = 1'b0;
        o_sender_start   = 1'b0;

        case (c_state)
            IDLE: begin
                if (i_cmd_get_sw) begin
                    sender_mode_next = 2'b00;
                    n_state          = SEND;
                end else if (i_cmd_get_w) begin
                    sender_mode_next = 2'b01;
                    n_state          = SEND;
                end else if (i_cmd_get_sr04) begin
                    sender_mode_next = 2'b10;
                    o_sr04_start     = 1'b1;
                    n_state          = WAIT_SR04;
                end else if (i_cmd_get_dht11) begin
                    sender_mode_next = 2'b11;
                    o_dht11_start    = 1'b1;
                    n_state          = WAIT_DHT11;
                end
            end
            WAIT_SR04: begin
                if (i_sr04_done) begin
                    n_state = SEND;
                end
            end
            WAIT_DHT11: begin
                if (i_dht11_done) begin
                    n_state = SEND;
                end
            end
            SEND: begin
                o_sender_start = 1'b1;
                n_state        = WAIT_SENDER;
            end
            WAIT_SENDER: begin
                if (i_sender_done) begin
                    n_state = IDLE;
                end
            end
            default: n_state = IDLE;
        endcase
    end

endmodule
