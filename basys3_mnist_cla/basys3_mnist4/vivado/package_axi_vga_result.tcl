# package_axi_vga_result.tcl
# Run in Vivado Tcl Console (no project open):
#   cd C:/Users/user/Desktop/basys3_mnist3
#   source vivado/package_axi_vga_result.tcl
#
# Output: build/ip_axi_vga_result (add this folder to IP Repositories)

set repo_root [file normalize [file join [file dirname [info script]] ..]]
set rtl_file  [file join $repo_root vivado rtl axi_vga_result.v]
set ip_dir    [file join $repo_root build ip_axi_vga_result]

if {![file exists $rtl_file]} {
    puts "ERROR: RTL not found: $rtl_file"
    return
}

file delete -force $ip_dir
create_project -in_memory -part xc7a35tcpg236-1
add_files -norecurse $rtl_file

set ip [ipx::package_project -root_dir $ip_dir -vendor xilinx.com -library user -taxonomy /UserIP -import_files]
set_property name axi_vga_result $ip
set_property display_name {AXI VGA MNIST Result} $ip
set_property description {Lightweight AXI-Lite VGA digit display (no framebuffer)} $ip
set_property version 1.0 $ip

ipx::update_checksums $ip
ipx::save_core $ip

puts "Packaged IP at: $ip_dir"