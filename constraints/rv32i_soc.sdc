# ==============================================================================
# RV32I SoC Timing Constraints (Target: 50 MHz / 20.0 ns, Sky130HD)
# ==============================================================================
create_clock -name clk -period 20.0 [get_ports {clk}]

set_clock_uncertainty 0.25 [get_clocks {clk}]
set_clock_transition  0.15 [get_clocks {clk}]

# Reset & Boot-Load / External GPIO Inputs (20% of clock period)
set_input_delay  -clock clk 4.0 [get_ports {rst_n prog_we prog_addr[*] prog_wdata[*] gpio_in[*]}]
set_input_transition 0.15       [get_ports {rst_n prog_we prog_addr[*] prog_wdata[*] gpio_in[*]}]

# External GPIO & UART TX Outputs (20% of clock period + 50 fF load)
set_output_delay -clock clk 4.0 [get_ports {gpio_out[*] uart_tx_pin}]
set_load 0.05                   [get_ports {gpio_out[*] uart_tx_pin}]