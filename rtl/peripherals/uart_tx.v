`timescale 1ns / 1ps

module uart_tx #(
    parameter CLKS_PER_BIT = 16
)(
    input  wire        clk,
    input  wire        rst_n,
    input  wire        sel,
    input  wire        we,
    input  wire [3:0]  wstrb,
    input  wire [3:0]  addr_offset,
    input  wire [31:0] wdata,
    output reg  [31:0] rdata,
    output reg         tx_serial,
    output wire        tx_busy
);
    localparam STATE_IDLE = 2'd0, STATE_START = 2'd1, STATE_DATA = 2'd2, STATE_STOP = 2'd3;

    reg [1:0]  state;
    reg [15:0] clk_cnt;
    reg [2:0]  bit_idx;
    reg [7:0]  tx_shift;

    assign tx_busy = (state != STATE_IDLE);
    wire tx_start = sel && we && (addr_offset == 4'h0) && wstrb[0] && !tx_busy;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= STATE_IDLE; clk_cnt <= 16'd0; bit_idx <= 3'd0;
            tx_shift <= 8'h00; tx_serial <= 1'b1;
        end else begin
            case (state)
                STATE_IDLE: begin
                    tx_serial <= 1'b1; clk_cnt <= 16'd0; bit_idx <= 3'd0;
                    if (tx_start) begin
                        tx_shift <= wdata[7:0];
                        state    <= STATE_START;
                    end
                end
                STATE_START: begin
                    tx_serial <= 1'b0;
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt <= 16'd0; state <= STATE_DATA;
                    end else clk_cnt <= clk_cnt + 16'd1;
                end
                STATE_DATA: begin
                    tx_serial <= tx_shift[bit_idx];
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt <= 16'd0;
                        if (bit_idx == 3'd7) begin
                            bit_idx <= 3'd0; state <= STATE_STOP;
                        end else bit_idx <= bit_idx + 3'd1;
                    end else clk_cnt <= clk_cnt + 16'd1;
                end
                STATE_STOP: begin
                    tx_serial <= 1'b1;
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt <= 16'd0; state <= STATE_IDLE;
                    end else clk_cnt <= clk_cnt + 16'd1;
                end
                default: state <= STATE_IDLE;
            endcase
        end
    end

    always @(*) begin
        case (addr_offset)
            4'h0:    rdata = {24'b0, tx_shift};
            4'h4:    rdata = {31'b0, tx_busy};
            default: rdata = 32'b0;
        endcase
    end
endmodule