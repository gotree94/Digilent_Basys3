# Vitis HLS 2022.2 Tcl script for calc_accel
open_project -reset calc_accel_hls
set_top calc_accel
add_files calc_accel.cpp
add_files -tb tb_calc_accel.cpp

open_solution -reset solution1
set_part {xc7a35tcpg236-1}
create_clock -period 10 -name default

csim_design
csynth_design
# cosim_design
export_design -format ip_catalog -output ./ip_export

exit
