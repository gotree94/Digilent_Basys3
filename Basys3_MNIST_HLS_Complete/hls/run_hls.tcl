# Save as UTF-8 WITHOUT BOM. Run from the hls directory:
# vitis_hls -f run_hls.tcl
open_project -reset mnist_hls_prj
set_top mnist_mlp
add_files src/mnist_mlp.cpp -cflags "-I./src"
add_files -tb tb/tb_mnist_mlp.cpp -cflags "-I./src -I./tb"
open_solution -reset solution1 -flow_target vivado
set_part {xc7a35tcpg236-1}
create_clock -period 10.0 -name default
csim_design
csynth_design
# Uncomment after C simulation and synthesis succeed:
# cosim_design
export_design -format ip_catalog -output ./ip_export
close_project
