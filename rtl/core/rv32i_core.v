`timescale 1ns / 1ps

module rv32i_core (
    input  wire        clk,
    input  wire        rst_n,
    // Instruction Memory Interface
    output wire [31:0] imem_addr,
    input  wire [31:0] imem_rdata,
    // Data Memory / Bus Interface
    output wire [31:0] dmem_addr,
    output wire [31:0] dmem_wdata,
    output wire [3:0]  dmem_wstrb,
    output wire        dmem_we,
    output wire        dmem_re,
    input  wire [31:0] dmem_rdata
);

    localparam NOP_INSTR = 32'h0000_0013; // ADDI x0, x0, 0

    // =========================================================================
    // 1. IF STAGE (Instruction Fetch)
    // =========================================================================
    reg  [31:0] pc_reg;
    wire [31:0] pc_plus4 = pc_reg + 32'd4;
    wire        stall_if, stall_id, flush_id, flush_ex;
    wire        ex_pc_redirect;
    wire [31:0] ex_target_pc;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            pc_reg <= 32'h0000_0000;
        else if (ex_pc_redirect)
            pc_reg <= ex_target_pc;
        else if (!stall_if)
            pc_reg <= pc_plus4;
    end

    assign imem_addr = pc_reg;

    // =========================================================================
    // IF / ID PIPELINE REGISTER
    // =========================================================================
    reg [31:0] if_id_pc;
    reg [31:0] if_id_pc_plus4;
    reg [31:0] if_id_instr;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            if_id_pc       <= 32'b0;
            if_id_pc_plus4 <= 32'b0;
            if_id_instr    <= NOP_INSTR;
        end else if (flush_id) begin
            if_id_pc       <= 32'b0;
            if_id_pc_plus4 <= 32'b0;
            if_id_instr    <= NOP_INSTR;
        end else if (!stall_id) begin
            if_id_pc       <= pc_reg;
            if_id_pc_plus4 <= pc_plus4;
            if_id_instr    <= imem_rdata;
        end
    end

    // =========================================================================
    // 2. ID STAGE (Instruction Decode & Register Read)
    // =========================================================================
    wire [6:0] id_opcode = if_id_instr[6:0];
    wire [4:0] id_rd     = if_id_instr[11:7];
    wire [2:0] id_funct3 = if_id_instr[14:12];
    wire [4:0] id_rs1    = if_id_instr[19:15];
    wire [4:0] id_rs2    = if_id_instr[24:20];
    wire [6:0] id_funct7 = if_id_instr[31:25];

    wire        id_reg_write, id_mem_read, id_mem_write;
    wire        id_branch, id_jump, id_jalr;
    wire        id_alu_src_a_pc, id_alu_src_b_imm, id_illegal;
    wire [1:0]  id_wb_sel;
    wire [2:0]  id_imm_sel;
    wire [3:0]  id_alu_ctrl;
    wire [31:0] id_imm;
    wire [31:0] id_rs1_data, id_rs2_data;

    // WB signals declared here for regfile write port
    reg         mem_wb_reg_write;
    reg  [4:0]  mem_wb_rd;
    wire [31:0] wb_data;

    control_unit u_ctrl (
        .opcode        (id_opcode),
        .funct3        (id_funct3),
        .funct7        (id_funct7),
        .reg_write     (id_reg_write),
        .mem_read      (id_mem_read),
        .mem_write     (id_mem_write),
        .branch        (id_branch),
        .jump          (id_jump),
        .jalr          (id_jalr),
        .alu_src_a_pc  (id_alu_src_a_pc),
        .alu_src_b_imm (id_alu_src_b_imm),
        .wb_sel        (id_wb_sel),
        .imm_sel       (id_imm_sel),
        .alu_ctrl      (id_alu_ctrl),
        .illegal_instr (id_illegal)
    );

    imm_gen u_imm (
        .instr   (if_id_instr),
        .imm_sel (id_imm_sel),
        .imm_out (id_imm)
    );

    regfile u_rf (
        .clk      (clk),
        .rst_n    (rst_n),
        .we       (mem_wb_reg_write),
        .rs1_addr (id_rs1),
        .rs2_addr (id_rs2),
        .rd_addr  (mem_wb_rd),
        .rd_data  (wb_data),
        .rs1_data (id_rs1_data),
        .rs2_data (id_rs2_data)
    );

    // =========================================================================
    // ID / EX PIPELINE REGISTER
    // =========================================================================
    reg        id_ex_reg_write, id_ex_mem_read, id_ex_mem_write;
    reg        id_ex_branch, id_ex_jump, id_ex_jalr;
    reg        id_ex_alu_src_a_pc, id_ex_alu_src_b_imm;
    reg [1:0]  id_ex_wb_sel;
    reg [2:0]  id_ex_funct3;
    reg [3:0]  id_ex_alu_ctrl;
    reg [4:0]  id_ex_rs1, id_ex_rs2, id_ex_rd;
    reg [31:0] id_ex_pc, id_ex_pc_plus4;
    reg [31:0] id_ex_rs1_data, id_ex_rs2_data, id_ex_imm;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            id_ex_reg_write     <= 1'b0;
            id_ex_mem_read      <= 1'b0;
            id_ex_mem_write     <= 1'b0;
            id_ex_branch        <= 1'b0;
            id_ex_jump          <= 1'b0;
            id_ex_jalr          <= 1'b0;
            id_ex_alu_src_a_pc  <= 1'b0;
            id_ex_alu_src_b_imm <= 1'b0;
            id_ex_wb_sel        <= 2'b00;
            id_ex_funct3        <= 3'b000;
            id_ex_alu_ctrl      <= 4'b0000;
            id_ex_rs1           <= 5'd0;
            id_ex_rs2           <= 5'd0;
            id_ex_rd            <= 5'd0;
            id_ex_pc            <= 32'b0;
            id_ex_pc_plus4      <= 32'b0;
            id_ex_rs1_data      <= 32'b0;
            id_ex_rs2_data      <= 32'b0;
            id_ex_imm           <= 32'b0;
        end else if (flush_ex) begin
            id_ex_reg_write     <= 1'b0;
            id_ex_mem_read      <= 1'b0;
            id_ex_mem_write     <= 1'b0;
            id_ex_branch        <= 1'b0;
            id_ex_jump          <= 1'b0;
            id_ex_jalr          <= 1'b0;
            id_ex_alu_src_a_pc  <= 1'b0;
            id_ex_alu_src_b_imm <= 1'b0;
            id_ex_wb_sel        <= 2'b00;
            id_ex_funct3        <= 3'b000;
            id_ex_alu_ctrl      <= 4'b0000;
            id_ex_rs1           <= 5'd0;
            id_ex_rs2           <= 5'd0;
            id_ex_rd            <= 5'd0;
            id_ex_pc            <= 32'b0;
            id_ex_pc_plus4      <= 32'b0;
            id_ex_rs1_data      <= 32'b0;
            id_ex_rs2_data      <= 32'b0;
            id_ex_imm           <= 32'b0;
        end else begin
            id_ex_reg_write     <= id_reg_write;
            id_ex_mem_read      <= id_mem_read;
            id_ex_mem_write     <= id_mem_write;
            id_ex_branch        <= id_branch;
            id_ex_jump          <= id_jump;
            id_ex_jalr          <= id_jalr;
            id_ex_alu_src_a_pc  <= id_alu_src_a_pc;
            id_ex_alu_src_b_imm <= id_alu_src_b_imm;
            id_ex_wb_sel        <= id_wb_sel;
            id_ex_funct3        <= id_funct3;
            id_ex_alu_ctrl      <= id_alu_ctrl;
            id_ex_rs1           <= id_rs1;
            id_ex_rs2           <= id_rs2;
            id_ex_rd            <= id_rd;
            id_ex_pc            <= if_id_pc;
            id_ex_pc_plus4      <= if_id_pc_plus4;
            id_ex_rs1_data      <= id_rs1_data;
            id_ex_rs2_data      <= id_rs2_data;
            id_ex_imm           <= id_imm;
        end
    end

    // =========================================================================
    // 3. EX STAGE (Execute, Forwarding & Branch Resolution)
    // =========================================================================
    wire [1:0]  forward_a, forward_b;
    wire [31:0] ex_mem_fwd_data;

    reg [31:0] fwd_rs1_data;
    reg [31:0] fwd_rs2_data;

    always @(*) begin
        case (forward_a)
            2'b10:   fwd_rs1_data = ex_mem_fwd_data;
            2'b01:   fwd_rs1_data = wb_data;
            default: fwd_rs1_data = id_ex_rs1_data;
        endcase

        case (forward_b)
            2'b10:   fwd_rs2_data = ex_mem_fwd_data;
            2'b01:   fwd_rs2_data = wb_data;
            default: fwd_rs2_data = id_ex_rs2_data;
        endcase
    end

    wire [31:0] alu_in_a = id_ex_alu_src_a_pc  ? id_ex_pc  : fwd_rs1_data;
    wire [31:0] alu_in_b = id_ex_alu_src_b_imm ? id_ex_imm : fwd_rs2_data;

    wire [31:0] ex_alu_result;
    wire        ex_zero, ex_lt_signed, ex_lt_unsigned;

    rv32i_alu u_alu (
        .a           (alu_in_a),
        .b           (alu_in_b),
        .alu_ctrl    (id_ex_alu_ctrl),
        .result      (ex_alu_result),
        .zero        (ex_zero),
        .lt_signed   (ex_lt_signed),
        .lt_unsigned (ex_lt_unsigned)
    );

    reg ex_branch_taken;
    always @(*) begin
        case (id_ex_funct3)
            3'b000:  ex_branch_taken = ex_zero;        // BEQ
            3'b001:  ex_branch_taken = !ex_zero;       // BNE
            3'b100:  ex_branch_taken = ex_lt_signed;   // BLT
            3'b101:  ex_branch_taken = !ex_lt_signed;  // BGE
            3'b110:  ex_branch_taken = ex_lt_unsigned; // BLTU
            3'b111:  ex_branch_taken = !ex_lt_unsigned;// BGEU
            default: ex_branch_taken = 1'b0;
        endcase
    end

    assign ex_pc_redirect = id_ex_jump || (id_ex_branch && ex_branch_taken);
    assign ex_target_pc   = id_ex_jalr ? ((fwd_rs1_data + id_ex_imm) & ~32'd1)
                                       : (id_ex_pc + id_ex_imm);

    // =========================================================================
    // EX / MEM PIPELINE REGISTER
    // =========================================================================
    reg        ex_mem_reg_write, ex_mem_mem_read, ex_mem_mem_write;
    reg [1:0]  ex_mem_wb_sel;
    reg [2:0]  ex_mem_funct3;
    reg [4:0]  ex_mem_rd;
    reg [31:0] ex_mem_alu_result;
    reg [31:0] ex_mem_rs2_data;
    reg [31:0] ex_mem_imm;
    reg [31:0] ex_mem_pc_plus4;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ex_mem_reg_write  <= 1'b0;
            ex_mem_mem_read   <= 1'b0;
            ex_mem_mem_write  <= 1'b0;
            ex_mem_wb_sel     <= 2'b00;
            ex_mem_funct3     <= 3'b000;
            ex_mem_rd         <= 5'd0;
            ex_mem_alu_result <= 32'b0;
            ex_mem_rs2_data   <= 32'b0;
            ex_mem_imm        <= 32'b0;
            ex_mem_pc_plus4   <= 32'b0;
        end else begin
            ex_mem_reg_write  <= id_ex_reg_write;
            ex_mem_mem_read   <= id_ex_mem_read;
            ex_mem_mem_write  <= id_ex_mem_write;
            ex_mem_wb_sel     <= id_ex_wb_sel;
            ex_mem_funct3     <= id_ex_funct3;
            ex_mem_rd         <= id_ex_rd;
            ex_mem_alu_result <= ex_alu_result;
            ex_mem_rs2_data   <= fwd_rs2_data;
            ex_mem_imm        <= id_ex_imm;
            ex_mem_pc_plus4   <= id_ex_pc_plus4;
        end
    end

    // =========================================================================
    // 4. MEM STAGE (Load/Store Alignment & Memory Interface)
    // =========================================================================
    wire [31:0] mem_load_data;

    lsu_align u_lsu (
        .funct3        (ex_mem_funct3),
        .addr_lsb      (ex_mem_alu_result[1:0]),
        .store_data_in (ex_mem_rs2_data),
        .load_data_in  (dmem_rdata),
        .mem_wstrb     (dmem_wstrb),
        .mem_wdata     (dmem_wdata),
        .load_data_out (mem_load_data)
    );

    assign dmem_addr = ex_mem_alu_result;
    assign dmem_we   = ex_mem_mem_write;
    assign dmem_re   = ex_mem_mem_read;

    // Value forwarded from EX/MEM back to EX
    assign ex_mem_fwd_data = (ex_mem_wb_sel == 2'b10) ? ex_mem_pc_plus4 :
                             (ex_mem_wb_sel == 2'b11) ? ex_mem_imm :
                                                        ex_mem_alu_result;

    // =========================================================================
    // MEM / WB PIPELINE REGISTER
    // =========================================================================
    reg [1:0]  mem_wb_wb_sel;
    reg [31:0] mem_wb_alu_result;
    reg [31:0] mem_wb_load_data;
    reg [31:0] mem_wb_pc_plus4;
    reg [31:0] mem_wb_imm;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mem_wb_reg_write  <= 1'b0;
            mem_wb_wb_sel     <= 2'b00;
            mem_wb_rd         <= 5'd0;
            mem_wb_alu_result <= 32'b0;
            mem_wb_load_data  <= 32'b0;
            mem_wb_pc_plus4   <= 32'b0;
            mem_wb_imm        <= 32'b0;
        end else begin
            mem_wb_reg_write  <= ex_mem_reg_write;
            mem_wb_wb_sel     <= ex_mem_wb_sel;
            mem_wb_rd         <= ex_mem_rd;
            mem_wb_alu_result <= ex_mem_alu_result;
            mem_wb_load_data  <= mem_load_data;
            mem_wb_pc_plus4   <= ex_mem_pc_plus4;
            mem_wb_imm        <= ex_mem_imm;
        end
    end

    // =========================================================================
    // 5. WB STAGE (Writeback Mux) & HAZARD UNIT
    // =========================================================================
    assign wb_data = (mem_wb_wb_sel == 2'b01) ? mem_wb_load_data :
                     (mem_wb_wb_sel == 2'b10) ? mem_wb_pc_plus4  :
                     (mem_wb_wb_sel == 2'b11) ? mem_wb_imm       :
                                                mem_wb_alu_result;

    hazard_unit u_hazard (
        .id_rs1         (id_rs1),
        .id_rs2         (id_rs2),
        .ex_rs1         (id_ex_rs1),
        .ex_rs2         (id_ex_rs2),
        .ex_rd          (id_ex_rd),
        .ex_mem_read    (id_ex_mem_read),
        .ex_pc_redirect (ex_pc_redirect),
        .mem_rd         (ex_mem_rd),
        .mem_reg_write  (ex_mem_reg_write),
        .wb_rd          (mem_wb_rd),
        .wb_reg_write   (mem_wb_reg_write),
        .forward_a      (forward_a),
        .forward_b      (forward_b),
        .stall_if       (stall_if),
        .stall_id       (stall_id),
        .flush_id       (flush_id),
        .flush_ex       (flush_ex)
    );

endmodule