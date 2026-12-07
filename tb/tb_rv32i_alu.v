`timescale 1ns / 1ps

module tb_rv32i_alu;

    reg  [31:0] a, b;
    reg  [3:0]  alu_ctrl;
    wire [31:0] result;
    wire        zero, lt_signed, lt_unsigned;

    integer pass_count = 0;
    integer fail_count = 0;

    rv32i_alu dut (
        .a(a),
        .b(b),
        .alu_ctrl(alu_ctrl),
        .result(result),
        .zero(zero),
        .lt_signed(lt_signed),
        .lt_unsigned(lt_unsigned)
    );

    task check;
        input [31:0] op_a;
        input [31:0] op_b;
        input [3:0]  ctrl;
        input [31:0] exp_res;
        input [63:0] name;
        begin
            a = op_a;
            b = op_b;
            alu_ctrl = ctrl;
            #10;
            if (result === exp_res) begin
                pass_count = pass_count + 1;
            end else begin
                $display("FAIL [%s]: a=%h b=%h ctrl=%b -> got %h, expected %h",
                         name, op_a, op_b, ctrl, result, exp_res);
                fail_count = fail_count + 1;
            end
        end
    endtask

    initial begin
        $dumpfile("tb_rv32i_alu.vcd");
        $dumpvars(0, tb_rv32i_alu);

        check(32'd15,        32'd27,        4'b0000, 32'd42,        "ADD");
        check(32'd10,        32'd25,        4'b0001, -32'd15,       "SUB");
        check(32'h0000_0001, 32'd4,         4'b0010, 32'h0000_0010, "SLL");
        check(-32'd5,        32'd3,         4'b0011, 32'd1,         "SLT");
        check(-32'd5,        32'd3,         4'b0100, 32'd0,         "SLTU");
        check(32'hFFFF_00FF, 32'h0F0F_0F0F, 4'b0101, 32'hF0F0_0FF0, "XOR");
        check(32'h8000_0000, 32'd4,         4'b0110, 32'h0800_0000, "SRL");
        check(32'h8000_0000, 32'd4,         4'b0111, 32'hF800_0000, "SRA");
        check(32'h1234_0000, 32'h0000_5678, 4'b1000, 32'h1234_5678, "OR");
        check(32'hFFFF_00FF, 32'h0F0F_F0F0, 4'b1001, 32'h0F0F_00F0, "AND");

        $display("=========================================");
        $display("RV32I ALU TEST COMPLETE: %0d PASSED, %0d FAILED", pass_count, fail_count);
        $display("=========================================");
        if (fail_count != 0) $fatal(1);
        $finish;
    end

endmodule
