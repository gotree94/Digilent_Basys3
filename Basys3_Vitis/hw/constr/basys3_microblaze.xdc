## Basys3 MicroBlaze + AXI Peripheral Project XDC
## Used with Vitis 2022.2 / Vivado 2022.2
##
## Notes:
## - sys_clock and reset are usually assigned by Basys3 board part / board automation.
## - AXI GPIO (SW/LED/BTN) and AXI UARTLite pins are usually assigned via board interface.
## - If you do NOT use board interface automation, uncomment the pin constraints below.
## - The custom AXI 7-segment IP exposes seg/an/dp as external ports and MUST be constrained.

## Clock (uncomment if not using board interface)
# set_property -dict { PACKAGE_PIN W5 IOSTANDARD LVCMOS33 } [get_ports sys_clock]
# create_clock -add -name sys_clk_pin -period 10.00 -waveform {0 5} [get_ports sys_clock]

## Reset (uncomment if not using board interface; BTNC used as reset)
# set_property -dict { PACKAGE_PIN U18 IOSTANDARD LVCMOS33 } [get_ports reset]

## USB-UART (uncomment if not using board interface)
# set_property -dict { PACKAGE_PIN B18 IOSTANDARD LVCMOS33 } [get_ports usb_uart_rxd]
# set_property -dict { PACKAGE_PIN A18 IOSTANDARD LVCMOS33 } [get_ports usb_uart_txd]

## Switches (uncomment if not using board interface / AXI GPIO board automation)
# set_property -dict { PACKAGE_PIN V17 IOSTANDARD LVCMOS33 } [get_ports {dip_switches_16bits_tri_i[0]}]
# set_property -dict { PACKAGE_PIN V16 IOSTANDARD LVCMOS33 } [get_ports {dip_switches_16bits_tri_i[1]}]
# set_property -dict { PACKAGE_PIN W16 IOSTANDARD LVCMOS33 } [get_ports {dip_switches_16bits_tri_i[2]}]
# set_property -dict { PACKAGE_PIN W17 IOSTANDARD LVCMOS33 } [get_ports {dip_switches_16bits_tri_i[3]}]
# set_property -dict { PACKAGE_PIN W15 IOSTANDARD LVCMOS33 } [get_ports {dip_switches_16bits_tri_i[4]}]
# set_property -dict { PACKAGE_PIN V15 IOSTANDARD LVCMOS33 } [get_ports {dip_switches_16bits_tri_i[5]}]
# set_property -dict { PACKAGE_PIN W14 IOSTANDARD LVCMOS33 } [get_ports {dip_switches_16bits_tri_i[6]}]
# set_property -dict { PACKAGE_PIN W13 IOSTANDARD LVCMOS33 } [get_ports {dip_switches_16bits_tri_i[7]}]
# set_property -dict { PACKAGE_PIN V2  IOSTANDARD LVCMOS33 } [get_ports {dip_switches_16bits_tri_i[8]}]
# set_property -dict { PACKAGE_PIN T3  IOSTANDARD LVCMOS33 } [get_ports {dip_switches_16bits_tri_i[9]}]
# set_property -dict { PACKAGE_PIN T2  IOSTANDARD LVCMOS33 } [get_ports {dip_switches_16bits_tri_i[10]}]
# set_property -dict { PACKAGE_PIN R3  IOSTANDARD LVCMOS33 } [get_ports {dip_switches_16bits_tri_i[11]}]
# set_property -dict { PACKAGE_PIN W2  IOSTANDARD LVCMOS33 } [get_ports {dip_switches_16bits_tri_i[12]}]
# set_property -dict { PACKAGE_PIN U1  IOSTANDARD LVCMOS33 } [get_ports {dip_switches_16bits_tri_i[13]}]
# set_property -dict { PACKAGE_PIN T1  IOSTANDARD LVCMOS33 } [get_ports {dip_switches_16bits_tri_i[14]}]
# set_property -dict { PACKAGE_PIN R2  IOSTANDARD LVCMOS33 } [get_ports {dip_switches_16bits_tri_i[15]}]

## LEDs (uncomment if not using board interface)
# set_property -dict { PACKAGE_PIN U16 IOSTANDARD LVCMOS33 } [get_ports {led_16bits_tri_o[0]}]
# set_property -dict { PACKAGE_PIN E19 IOSTANDARD LVCMOS33 } [get_ports {led_16bits_tri_o[1]}]
# set_property -dict { PACKAGE_PIN U19 IOSTANDARD LVCMOS33 } [get_ports {led_16bits_tri_o[2]}]
# set_property -dict { PACKAGE_PIN V19 IOSTANDARD LVCMOS33 } [get_ports {led_16bits_tri_o[3]}]
# set_property -dict { PACKAGE_PIN W18 IOSTANDARD LVCMOS33 } [get_ports {led_16bits_tri_o[4]}]
# set_property -dict { PACKAGE_PIN U15 IOSTANDARD LVCMOS33 } [get_ports {led_16bits_tri_o[5]}]
# set_property -dict { PACKAGE_PIN U14 IOSTANDARD LVCMOS33 } [get_ports {led_16bits_tri_o[6]}]
# set_property -dict { PACKAGE_PIN V14 IOSTANDARD LVCMOS33 } [get_ports {led_16bits_tri_o[7]}]
# set_property -dict { PACKAGE_PIN V13 IOSTANDARD LVCMOS33 } [get_ports {led_16bits_tri_o[8]}]
# set_property -dict { PACKAGE_PIN V3  IOSTANDARD LVCMOS33 } [get_ports {led_16bits_tri_o[9]}]
# set_property -dict { PACKAGE_PIN W3  IOSTANDARD LVCMOS33 } [get_ports {led_16bits_tri_o[10]}]
# set_property -dict { PACKAGE_PIN U3  IOSTANDARD LVCMOS33 } [get_ports {led_16bits_tri_o[11]}]
# set_property -dict { PACKAGE_PIN P3  IOSTANDARD LVCMOS33 } [get_ports {led_16bits_tri_o[12]}]
# set_property -dict { PACKAGE_PIN N3  IOSTANDARD LVCMOS33 } [get_ports {led_16bits_tri_o[13]}]
# set_property -dict { PACKAGE_PIN P1  IOSTANDARD LVCMOS33 } [get_ports {led_16bits_tri_o[14]}]
# set_property -dict { PACKAGE_PIN L1  IOSTANDARD LVCMOS33 } [get_ports {led_16bits_tri_o[15]}]

## Push Buttons (uncomment if not using board interface)
# set_property -dict { PACKAGE_PIN T18 IOSTANDARD LVCMOS33 } [get_ports {push_buttons_5bits_tri_i[0]}] ;# BTNU
# set_property -dict { PACKAGE_PIN W19 IOSTANDARD LVCMOS33 } [get_ports {push_buttons_5bits_tri_i[1]}] ;# BTNL
# set_property -dict { PACKAGE_PIN T17 IOSTANDARD LVCMOS33 } [get_ports {push_buttons_5bits_tri_i[2]}] ;# BTNR
# set_property -dict { PACKAGE_PIN U17 IOSTANDARD LVCMOS33 } [get_ports {push_buttons_5bits_tri_i[3]}] ;# BTND
# set_property -dict { PACKAGE_PIN U18 IOSTANDARD LVCMOS33 } [get_ports {push_buttons_5bits_tri_i[4]}] ;# BTNC (if used as GPIO, do NOT also use as reset)

## 7-Segment Display (custom AXI IP external ports) - REQUIRED
set_property -dict { PACKAGE_PIN W7 IOSTANDARD LVCMOS33 } [get_ports {seg[0]}]
set_property -dict { PACKAGE_PIN W6 IOSTANDARD LVCMOS33 } [get_ports {seg[1]}]
set_property -dict { PACKAGE_PIN U8 IOSTANDARD LVCMOS33 } [get_ports {seg[2]}]
set_property -dict { PACKAGE_PIN V8 IOSTANDARD LVCMOS33 } [get_ports {seg[3]}]
set_property -dict { PACKAGE_PIN U5 IOSTANDARD LVCMOS33 } [get_ports {seg[4]}]
set_property -dict { PACKAGE_PIN V5 IOSTANDARD LVCMOS33 } [get_ports {seg[5]}]
set_property -dict { PACKAGE_PIN U7 IOSTANDARD LVCMOS33 } [get_ports {seg[6]}]
set_property -dict { PACKAGE_PIN V7 IOSTANDARD LVCMOS33 } [get_ports dp]

set_property -dict { PACKAGE_PIN U2 IOSTANDARD LVCMOS33 } [get_ports {an[0]}]
set_property -dict { PACKAGE_PIN U4 IOSTANDARD LVCMOS33 } [get_ports {an[1]}]
set_property -dict { PACKAGE_PIN V4 IOSTANDARD LVCMOS33 } [get_ports {an[2]}]
set_property -dict { PACKAGE_PIN W4 IOSTANDARD LVCMOS33 } [get_ports {an[3]}]

## Configuration
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property CFGBVS VCCO [current_design]
