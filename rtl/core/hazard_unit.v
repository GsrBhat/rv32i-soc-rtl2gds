`timescale 1ns / 1ps

module hazard_unit (
    // ID stage source registers
    input  wire [4:0] id_rs1,
    input  wire [4:0] id_rs2,
    // EX stage source/dest & control
    input  wire [4:0] ex_rs1,
    input  wire [4:0] ex_rs2,
    input  wire [4:0] ex_rd,
    input  wire       ex_mem_read,
    input  wire       ex_pc_redirect, // Branch taken or JAL/JALR in EX
    // MEM stage dest & control
    input  wire [4:0] mem_rd,
    input  wire       mem_reg_write,
    // WB stage dest & control
    input  wire [4:0] wb_rd,
    input  wire       wb_reg_write,
    // Forwarding mux selects: 00 = regfile, 01 = MEM/WB, 10 = EX/MEM
    output reg  [1:0] forward_a,
    output reg  [1:0] forward_b,
    // Pipeline stall & flush controls
    output wire       stall_if,
    output wire       stall_id,
    output wire       flush_id,
    output wire       flush_ex
);

    // EX/MEM and MEM/WB data forwarding to EX stage
    always @(*) begin
        if (mem_reg_write && (mem_rd != 5'd0) && (mem_rd == ex_rs1))
            forward_a = 2'b10;
        else if (wb_reg_write && (wb_rd != 5'd0) && (wb_rd == ex_rs1))
            forward_a = 2'b01;
        else
            forward_a = 2'b00;

        if (mem_reg_write && (mem_rd != 5'd0) && (mem_rd == ex_rs2))
            forward_b = 2'b10;
        else if (wb_reg_write && (wb_rd != 5'd0) && (wb_rd == ex_rs2))
            forward_b = 2'b01;
        else
            forward_b = 2'b00;
    end

    // Load-use hazard detection (1-cycle bubble when EX load feeds ID consumer)
    wire load_use_hazard = ex_mem_read && (ex_rd != 5'd0) &&
                           ((ex_rd == id_rs1) || (ex_rd == id_rs2));

    assign stall_if = load_use_hazard;
    assign stall_id = load_use_hazard;
    assign flush_id = ex_pc_redirect;
    assign flush_ex = load_use_hazard || ex_pc_redirect;

endmodule