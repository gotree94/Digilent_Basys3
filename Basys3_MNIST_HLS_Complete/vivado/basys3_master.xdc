## Basys3 100 MHz clock (verify against Digilent master XDC)
set_property PACKAGE_PIN W5 [get_ports clk]
set_property IOSTANDARD LVCMOS33 [get_ports clk]
create_clock -add -name sys_clk_pin -period 10.00 -waveform {0 5} [get_ports clk]

## UART pins must be confirmed against the exact Basys3 master XDC revision.
## Uncomment and rename ports only after checking the board reference file.
# set_property PACKAGE_PIN A18 [get_ports uart_rxd]
# set_property IOSTANDARD LVCMOS33 [get_ports uart_rxd]
# set_property PACKAGE_PIN B18 [get_ports uart_txd]
# set_property IOSTANDARD LVCMOS33 [get_ports uart_txd]
