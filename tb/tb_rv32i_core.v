`timescale 1ns / 1ps

module tb_rv32i_core;

    reg         clk = 0;
    reg         rst_n = 0;
    wire [31:0] imem_addr;
    wire [31:0] imem_rdata;
    wire [31:0] dmem_addr;
    wire [31:0] dmem_wdata;
    wire [3:0]  dmem_wstrb;
    wire        dmem_we;
    wire        dmem_re;
    wire [31:0] dmem_rdata;

    always #5 clk = ~clk;

    // 64-word Instruction ROM & 64-word Data RAM
    reg [31:0] imem [0:63];
    reg [31:0] dmem [0:63];
    integer i;

    assign imem_rdata = imem[imem_addr[7:2]];
    assign dmem_rdata = dmem[dmem_addr[7:2]];

    always @(posedge clk) begin
        if (dmem_we) begin
            if (dmem_wstrb[0]) dmem[dmem_addr[7:2]][7:0]   <= dmem_wdata[7:0];
            if (dmem_wstrb[1]) dmem[dmem_addr[7:2]][15:8]  <= dmem_wdata[15:8];
            if (dmem_wstrb[2]) dmem[dmem_addr[7:2]][23:16] <= dmem_wdata[23:16];
            if (dmem_wstrb[3]) dmem[dmem_addr[7:2]][31:24] <= dmem_wdata[31:24];
        end
    end

    rv32i_core dut (
        .clk        (clk),
        .rst_n      (rst_n),
        .imem_addr  (imem_addr),
        .imem_rdata (imem_rdata),
        .dmem_addr  (dmem_addr),
        .dmem_wdata (dmem_wdata),
        .dmem_wstrb (dmem_wstrb),
        .dmem_we    (dmem_we),
        .dmem_re    (dmem_re),
        .dmem_rdata (dmem_rdata)
    );

    initial begin
        $dumpfile("tb_rv32i_core.vcd");
        $dumpvars(0, tb_rv32i_core);

        for (i = 0; i < 64; i = i + 1) begin
            imem[i] = 32'h0000_0013; // NOP
            dmem[i] = 32'h0000_0000;
        end

        // RV32I Machine Code Program:
        // 0x00: addi x1, x0, 0      (a = 0)
        // 0x04: addi x2, x0, 1      (b = 1)
        // 0x08: addi x3, x0, 6      (loop count = 6 -> computes F(7) = 13)
        // loop (0x0C):
        // 0x0C: add  x4, x1, x2     (next = a + b)  [RAW forwarding test]
        // 0x10: addi x1, x2, 0      (a = b)
        // 0x14: addi x2, x4, 0      (b = next)       [EX/MEM -> EX forwarding]
        // 0x18: addi x3, x3, -1     (count--)
        // 0x1C: bne  x3, x0, -16    (if count != 0 goto 0x0C) [Branch flush test]
        // 0x20: sw   x2, 0(x0)      (store F(7)=13 to dmem[0])
        // 0x24: lw   x5, 0(x0)      (load dmem[0] into x5)
        // 0x28: addi x6, x5, 7      (x6 = 13 + 7 = 20) [1-cycle Load-Use Stall test!]
        // 0x2C: jal  x10, 12        (call subroutine at 0x38, x10 = 0x30)
        // 0x30: sw   x6, 4(x0)      (store final result 25 to dmem[1])
        // 0x34: jal  x0, 0          (halt loop)
        // sub (0x38):
        // 0x38: addi x6, x6, 5      (x6 = 20 + 5 = 25)
        // 0x3C: jalr x0, 0(x10)     (return to 0x30)

        imem[0]  = 32'h0000_0093;
        imem[1]  = 32'h0010_0113;
        imem[2]  = 32'h0060_0193;
        imem[3]  = 32'h0020_8233;
        imem[4]  = 32'h0001_0093;
        imem[5]  = 32'h0002_0113;
        imem[6]  = 32'hfff1_8193;
        imem[7]  = 32'hfe01_98e3;
        imem[8]  = 32'h0020_2023;
        imem[9]  = 32'h0000_2283;
        imem[10] = 32'h0072_8313;
        imem[11] = 32'h00c0_056f;
        imem[12] = 32'h0060_2223;
        imem[13] = 32'h0000_006f;
        imem[14] = 32'h0053_0313;
        imem[15] = 32'h0005_0067;

        #15 rst_n = 1;
        repeat (80) @(posedge clk);

        $display("=================================================");
        $display("dmem[0] (Fibonacci F7, exp 13) : %0d", dmem[0]);
        $display("dmem[1] (Load-Use+JALR, exp 25): %0d", dmem[1]);
        $display("=================================================");

        if ((dmem[0] === 32'd13) && (dmem[1] === 32'd25)) begin
            $display("PASS: 5-STAGE PIPELINED RV32I CORE VERIFIED!");
        end else begin
            $display("FAIL: Unexpected pipeline state!");
            $fatal(1);
        end
        $finish;
    end

endmodule