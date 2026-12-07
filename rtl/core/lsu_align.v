`timescale 1ns / 1ps

module lsu_align (
    input  wire [2:0]  funct3,
    input  wire [1:0]  addr_lsb,
    input  wire [31:0] store_data_in,
    input  wire [31:0] load_data_in,
    output reg  [3:0]  mem_wstrb,
    output reg  [31:0] mem_wdata,
    output reg  [31:0] load_data_out
);

    // Store alignment & byte strobes (SB=000, SH=001, SW=010)
    always @(*) begin
        mem_wstrb = 4'b0000;
        mem_wdata = store_data_in;
        case (funct3)
            3'b000: begin // SB
                mem_wstrb = 4'b0001 << addr_lsb;
                mem_wdata = {4{store_data_in[7:0]}};
            end
            3'b001: begin // SH
                mem_wstrb = addr_lsb[1] ? 4'b1100 : 4'b0011;
                mem_wdata = {2{store_data_in[15:0]}};
            end
            3'b010: begin // SW
                mem_wstrb = 4'b1111;
                mem_wdata = store_data_in;
            end
            default: begin
                mem_wstrb = 4'b0000;
                mem_wdata = 32'b0;
            end
        endcase
    end

    // Load byte/halfword extraction & sign/zero extension
    reg [7:0]  sel_byte;
    reg [15:0] sel_half;

    always @(*) begin
        case (addr_lsb)
            2'b00: sel_byte = load_data_in[7:0];
            2'b01: sel_byte = load_data_in[15:8];
            2'b10: sel_byte = load_data_in[23:16];
            2'b11: sel_byte = load_data_in[31:24];
        endcase

        sel_half = addr_lsb[1] ? load_data_in[31:16] : load_data_in[15:0];

        case (funct3)
            3'b000: load_data_out = {{24{sel_byte[7]}}, sel_byte};   // LB
            3'b001: load_data_out = {{16{sel_half[15]}}, sel_half};  // LH
            3'b010: load_data_out = load_data_in;                    // LW
            3'b100: load_data_out = {24'b0, sel_byte};               // LBU
            3'b101: load_data_out = {16'b0, sel_half};               // LHU
            default: load_data_out = load_data_in;
        endcase
    end

endmodule