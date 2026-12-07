`timescale 1ns / 1ps

module gpio_mmio (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        sel,
    input  wire        we,
    input  wire [3:0]  wstrb,
    input  wire [3:0]  addr_offset,
    input  wire [31:0] wdata,
    output reg  [31:0] rdata,
    input  wire [7:0]  gpio_in,
    output reg  [7:0]  gpio_out
);
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            gpio_out <= 8'h00;
        else if (sel && we && (addr_offset == 4'h0) && wstrb[0])
            gpio_out <= wdata[7:0];
    end

    always @(*) begin
        case (addr_offset)
            4'h0:    rdata = {24'b0, gpio_out};
            4'h4:    rdata = {24'b0, gpio_in};
            default: rdata = 32'b0;
        endcase
    end
endmodule