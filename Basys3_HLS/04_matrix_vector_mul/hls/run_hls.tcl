open_project -reset matvec4x4_hls
set_top matvec4x4
add_files matvec4x4.cpp
add_files -tb tb_matvec4x4.cpp

open_solution -reset solution1
set_part {xc7a35tcpg236-1}
create_clock -period 10 -name default

csim_design
csynth_design
export_design -format ip_catalog -output ./ip_export
exit
