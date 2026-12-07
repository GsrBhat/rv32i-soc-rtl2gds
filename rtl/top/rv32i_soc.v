`timescale 1ns / 1ps

module rv32i_soc #(
    parameter IMEM_WORDS   = 64,
    parameter DMEM_WORDS   = 64,
    parameter CLKS_PER_BIT = 16
)(
    input  wire        clk,
    input  wire        rst_n,
    input  wire        prog_we,
    input  wire [5:0]  prog_addr,
    input  wire [31:0] prog_wdata,
    input  wire [7:0]  gpio_in,
    output wire [7:0]  gpio_out,
    output wire        uart_tx_pin
);

    wire [31:0] imem_addr;
    wire [31:0] imem_rdata;
    wire [31:0] dmem_addr;
    wire [31:0] dmem_wdata;
    wire [3:0]  dmem_wstrb;
    wire        dmem_we;
    wire        dmem_re;
    wire [31:0] dmem_rdata;

    rv32i_core u_core (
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

    reg [31:0] imem [0:IMEM_WORDS-1];

    always @(posedge clk) begin
        if (prog_we)
            imem[prog_addr] <= prog_wdata;
    end

    assign imem_rdata = imem[imem_addr[7:2]];

    wire sel_dmem = (dmem_addr[31:8] == 24'h0000_10);
    wire sel_gpio = (dmem_addr[31:4] == 28'h1000_000);
    wire sel_uart = (dmem_addr[31:4] == 28'h1000_001);

    reg [31:0] dmem [0:DMEM_WORDS-1];
    wire [5:0] dmem_word_addr = dmem_addr[7:2];

    always @(posedge clk) begin
        if (sel_dmem && dmem_we) begin
            if (dmem_wstrb[0]) dmem[dmem_word_addr][7:0]   <= dmem_wdata[7:0];
            if (dmem_wstrb[1]) dmem[dmem_word_addr][15:8]  <= dmem_wdata[15:8];
            if (dmem_wstrb[2]) dmem[dmem_word_addr][23:16] <= dmem_wdata[23:16];
            if (dmem_wstrb[3]) dmem[dmem_word_addr][31:24] <= dmem_wdata[31:24];
        end
    end

    wire [31:0] dmem_ram_rdata = dmem[dmem_word_addr];
    wire [31:0] gpio_rdata;
    wire [31:0] uart_rdata;
    wire        uart_tx_busy;

    gpio_mmio u_gpio (
        .clk         (clk),
        .rst_n       (rst_n),
        .sel         (sel_gpio),
        .we          (dmem_we),
        .wstrb       (dmem_wstrb),
        .addr_offset (dmem_addr[3:0]),
        .wdata       (dmem_wdata),
        .rdata       (gpio_rdata),
        .gpio_in     (gpio_in),
        .gpio_out    (gpio_out)
    );

    uart_tx #(
        .CLKS_PER_BIT(CLKS_PER_BIT)
    ) u_uart (
        .clk         (clk),
        .rst_n       (rst_n),
        .sel         (sel_uart),
        .we          (dmem_we),
        .wstrb       (dmem_wstrb),
        .addr_offset (dmem_addr[3:0]),
        .wdata       (dmem_wdata),
        .rdata       (uart_rdata),
        .tx_serial   (uart_tx_pin),
        .tx_busy     (uart_tx_busy)
    );

    assign dmem_rdata = sel_dmem ? dmem_ram_rdata :
                        sel_gpio ? gpio_rdata     :
                        sel_uart ? uart_rdata     :
                                   32'h0000_0000;

    /* verilator lint_off UNUSED */
    wire _unused_ok = &{1'b0, imem_addr[31:8], imem_addr[1:0], dmem_re, uart_tx_busy};
    /* verilator lint_on UNUSED */

endmodule