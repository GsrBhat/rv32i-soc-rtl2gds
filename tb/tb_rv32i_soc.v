`timescale 1ns / 1ps

module tb_rv32i_soc;

    localparam CLKS_PER_BIT = 16;

    reg         clk = 0;
    reg         rst_n = 0;
    reg         prog_we = 0;
    reg  [5:0]  prog_addr = 0;
    reg  [31:0] prog_wdata = 0;
    reg  [7:0]  gpio_in = 8'h3C;
    wire [7:0]  gpio_out;
    wire        uart_tx_pin;

    always #5 clk = ~clk;

    rv32i_soc #(
        .IMEM_WORDS   (64),
        .DMEM_WORDS   (64),
        .CLKS_PER_BIT (CLKS_PER_BIT)
    ) dut (
        .clk         (clk),
        .rst_n       (rst_n),
        .prog_we     (prog_we),
        .prog_addr   (prog_addr),
        .prog_wdata  (prog_wdata),
        .gpio_in     (gpio_in),
        .gpio_out    (gpio_out),
        .uart_tx_pin (uart_tx_pin)
    );

    task load_word(input [5:0] addr, input [31:0] word);
        begin
            @(negedge clk);
            prog_we    = 1'b1;
            prog_addr  = addr;
            prog_wdata = word;
            @(posedge clk);
            #1 prog_we = 1'b0;
        end
    endtask

    // Behavioral UART Receiver to capture serial frames from uart_tx_pin
    task capture_uart_byte(output [7:0] rx_byte);
        integer b;
        begin
            @(negedge uart_tx_pin); // Wait for start bit
            repeat (CLKS_PER_BIT + (CLKS_PER_BIT / 2)) @(posedge clk);
            for (b = 0; b < 8; b = b + 1) begin
                rx_byte[b] = uart_tx_pin;
                repeat (CLKS_PER_BIT) @(posedge clk);
            end
        end
    endtask

    reg [7:0] rx_char_0, rx_char_1;

    initial begin
        $dumpfile("tb_rv32i_soc.vcd");
        $dumpvars(0, tb_rv32i_soc);

        // Preload IMEM with NOPs while in reset
        for (int i = 0; i < 64; i = i + 1)
            load_word(i[5:0], 32'h0000_0013);

        // RV32I SoC Firmware:
        // 0x00: lui   x1, 0x10000      (x1 = 0x1000_0000 peripheral base)
        // 0x04: lw    x2, 4(x1)        (x2 = gpio_in = 0x3C)
        // 0x08: addi  x2, x2, 5        (x2 = 0x41)
        // 0x0C: sw    x2, 0(x1)        (gpio_out = 0x41)
        // 0x10: addi  x3, x0, 0x4F     (x3 = 'O')
        // 0x14: sw    x3, 0x10(x1)     (UART TX = 'O')
        // poll1 (0x18):
        // 0x18: lw    x4, 0x14(x1)     (x4 = uart tx_busy)
        // 0x1C: bne   x4, x0, -4       (wait until tx_busy == 0)
        // 0x20: addi  x3, x0, 0x4B     (x3 = 'K')
        // 0x24: sw    x3, 0x10(x1)     (UART TX = 'K')
        // 0x28: jal   x0, 0            (halt)

        load_word(6'd0,  32'h1000_00b7);
        load_word(6'd1,  32'h0040_a103);
        load_word(6'd2,  32'h0051_0113);
        load_word(6'd3,  32'h0020_a023);
        load_word(6'd4,  32'h04f0_0193);
        load_word(6'd5,  32'h0030_a823);
        load_word(6'd6,  32'h0140_a203);
        load_word(6'd7,  32'hfe02_1ee3);
        load_word(6'd8,  32'h04b0_0193);
        load_word(6'd9,  32'h0030_a823);
        load_word(6'd10, 32'h0000_006f);

        // Release reset and capture the two UART bytes in parallel
        #20 rst_n = 1;

        capture_uart_byte(rx_char_0);
        capture_uart_byte(rx_char_1);
        repeat (20) @(posedge clk);

        $display("=================================================");
        $display("GPIO_OUT (exp 0x41)     : 0x%02h", gpio_out);
        $display("UART RX  (exp 'O','K')  : '%c' (0x%02h), '%c' (0x%02h)",
                 rx_char_0, rx_char_0, rx_char_1, rx_char_1);
        $display("=================================================");

        if ((gpio_out === 8'h41) && (rx_char_0 === "O") && (rx_char_1 === "K")) begin
            $display("PASS: FULL RV32I SOC (CORE + MMIO GPIO + UART TX) VERIFIED!");
        end else begin
            $display("FAIL: SoC peripheral mismatch!");
            $fatal(1);
        end
        $finish;
    end

endmodule