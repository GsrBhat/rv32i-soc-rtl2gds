`timescale 1ns / 1ps

module tb_id_blocks;
    reg clk = 0, rst_n = 0, we = 0;
    reg [4:0] rs1, rs2, rd;
    reg [31:0] rd_data, instr;
    wire [31:0] rs1_data, rs2_data, imm_out;
    wire reg_write, mem_read, mem_write, branch, jump, jalr, alu_src_a_pc, alu_src_b_imm, illegal_instr;
    wire [1:0] wb_sel;
    wire [2:0] imm_sel;
    wire [3:0] alu_ctrl;
    integer pass_count = 0, fail_count = 0;

    always #5 clk = ~clk;

    regfile u_rf (.clk(clk), .rst_n(rst_n), .we(we), .rs1_addr(rs1), .rs2_addr(rs2), .rd_addr(rd), .rd_data(rd_data), .rs1_data(rs1_data), .rs2_data(rs2_data));
    control_unit u_ctrl (.opcode(instr[6:0]), .funct3(instr[14:12]), .funct7(instr[31:25]), .reg_write(reg_write), .mem_read(mem_read), .mem_write(mem_write), .branch(branch), .jump(jump), .jalr(jalr), .alu_src_a_pc(alu_src_a_pc), .alu_src_b_imm(alu_src_b_imm), .wb_sel(wb_sel), .imm_sel(imm_sel), .alu_ctrl(alu_ctrl), .illegal_instr(illegal_instr));
    imm_gen u_imm (.instr(instr), .imm_sel(imm_sel), .imm_out(imm_out));

    task check_cond(input cond, input [127:0] msg);
        if (cond) pass_count = pass_count + 1;
        else begin $display("FAIL: %s", msg); fail_count = fail_count + 1; end
    endtask

    initial begin
        #12 rst_n = 1;
        @(negedge clk); we = 1; rd = 5'd0; rd_data = 32'hDEAD_BEEF; rs1 = 5'd0;
        @(posedge clk); #1; check_cond(rs1_data === 32'd0, "x0 zero");
        @(negedge clk); we = 1; rd = 5'd5; rd_data = 32'h1234_5678; rs1 = 5'd5; #1;
        check_cond(rs1_data === 32'h1234_5678, "WB->ID bypass");
        @(posedge clk); #1; we = 0; check_cond(rs1_data === 32'h1234_5678, "x5 write");
        instr = 32'hff000093; #2; check_cond(reg_write && alu_src_b_imm && !illegal_instr && (imm_out === -32'd16), "ADDI");
        instr = 32'h0020a623; #2; check_cond(mem_write && !reg_write && (imm_out === 32'd12), "SW");
        instr = 32'hfe208ce3; #2; check_cond(branch && (imm_out === -32'd8), "BEQ");
        instr = 32'h123451b7; #2; check_cond(reg_write && (wb_sel == 2'b11) && (imm_out === 32'h1234_5000), "LUI");
        instr = 32'h010000ef; #2; check_cond(jump && reg_write && (imm_out === 32'd16), "JAL");
        $display("ID BLOCKS TEST COMPLETE: %0d PASSED, %0d FAILED", pass_count, fail_count);
        if (fail_count != 0) $fatal(1);
        $finish;
    end
endmodule
