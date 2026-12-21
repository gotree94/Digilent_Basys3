open_project -reset fir_filter_hls
set_top fir_filter
add_files fir_filter.cpp
add_files -tb tb_fir_filter.cpp

open_solution -reset solution1
set_part {xc7a35tcpg236-1}
create_clock -period 10 -name default

csim_design
csynth_design
export_design -format ip_catalog -output ./ip_export
exit
