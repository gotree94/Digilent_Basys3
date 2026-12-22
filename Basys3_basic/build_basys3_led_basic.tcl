set script_dir [file dirname [file normalize [info script]]]
set project_name "basys3_led_basic"
set project_dir [file join $script_dir "${project_name}_prj"]
set src_dir [file join $script_dir "src"]

file mkdir $src_dir

set v_file [file join $src_dir "led_basic.v"]
set xdc_file [file join $src_dir "basys3_led_basic.xdc"]

set v_src {
`timescale 1ns / 1ps
// ============================================================
// Basys3 Basic Example 01: LED Basic Output
// - Demonstrates simple combinational output to LEDs
// - Some LEDs are driven by constants, others by a small pattern
// ============================================================
module led_basic (
    output wire [15:0] led   // LD15..LD0
);

    // Turn on LD0, LD2, LD4, LD6 with a fixed pattern (0b0101_0101 on lower byte)
    // Turn on LD15 and LD8 to show upper-bit control
    assign led[7:0]   = 8'b0101_0101;
    assign led[15:8]  = 8'b1000_0001;

endmodule
}

set fp [open $v_file "w"]
puts -nonewline $fp $v_src
close $fp

set xdc_src {
## Basys3 LED Basic Constraints (Example 01)
## Only LED pins are used in this example.


## LEDs
set_property -dict { PACKAGE_PIN U16 IOSTANDARD LVCMOS33 } [get_ports {led[0]}]
set_property -dict { PACKAGE_PIN E19 IOSTANDARD LVCMOS33 } [get_ports {led[1]}]
set_property -dict { PACKAGE_PIN U19 IOSTANDARD LVCMOS33 } [get_ports {led[2]}]
set_property -dict { PACKAGE_PIN V19 IOSTANDARD LVCMOS33 } [get_ports {led[3]}]
set_property -dict { PACKAGE_PIN W18 IOSTANDARD LVCMOS33 } [get_ports {led[4]}]
set_property -dict { PACKAGE_PIN U15 IOSTANDARD LVCMOS33 } [get_ports {led[5]}]
set_property -dict { PACKAGE_PIN U14 IOSTANDARD LVCMOS33 } [get_ports {led[6]}]
set_property -dict { PACKAGE_PIN V14 IOSTANDARD LVCMOS33 } [get_ports {led[7]}]
set_property -dict { PACKAGE_PIN V13 IOSTANDARD LVCMOS33 } [get_ports {led[8]}]
set_property -dict { PACKAGE_PIN V3  IOSTANDARD LVCMOS33 } [get_ports {led[9]}]
set_property -dict { PACKAGE_PIN W3  IOSTANDARD LVCMOS33 } [get_ports {led[10]}]
set_property -dict { PACKAGE_PIN U3  IOSTANDARD LVCMOS33 } [get_ports {led[11]}]
set_property -dict { PACKAGE_PIN P3  IOSTANDARD LVCMOS33 } [get_ports {led[12]}]
set_property -dict { PACKAGE_PIN N3  IOSTANDARD LVCMOS33 } [get_ports {led[13]}]
set_property -dict { PACKAGE_PIN P1  IOSTANDARD LVCMOS33 } [get_ports {led[14]}]
set_property -dict { PACKAGE_PIN L1  IOSTANDARD LVCMOS33 } [get_ports {led[15]}]


## Configuration options (optional but recommended)
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property CFGBVS VCCO [current_design]
}

set fp [open $xdc_file "w"]
puts -nonewline $fp $xdc_src
close $fp

create_project $project_name $project_dir -part xc7a35tcpg236-1 -force

set basys3_parts [lsort [get_board_parts -quiet -filter {NAME =~ "*basys3*"}]]
if {[llength $basys3_parts] > 0} {
    set_property board_part [lindex $basys3_parts end] [current_project]
    puts "INFO:Board part: [lindex $basys3_parts end]"
} else {
    puts "INFO:No Basys3 board_part installed; using part xc7a35tcpg236-1 only."
}

add_files -fileset sources_1 $v_file
add_files -fileset constrs_1 $xdc_file

set_property top led_basic [current_fileset]
update_compile_order -fileset sources_1

launch_runs synth_1 -jobs 4
wait_on_run synth_1
if {[get_property PROGRESS [get_runs synth_1]] != "100%"} {
    error "ERROR:Synthesis failed"
}

launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
if {[get_property PROGRESS [get_runs impl_1]] != "100%"} {
    error "ERROR:Implementation/bitstream failed"
}

set bit_candidates [glob -nocomplain [file join $project_dir "${project_name}.runs" "impl_1" "*.bit"]]
if {[llength $bit_candidates] > 0} {
    puts "INFO:Bitstream: [lindex $bit_candidates 0]"
} else {
    error "ERROR:Bitstream not found"
}
