# Vitis HLS 2022.2 Tcl script for MNIST MLP (784-32-10) inference IP
# Run: vitis_hls -f run_hls.tcl

open_project -reset mnist_mlp_hls
set_top mnist_mlp

add_files src/mnist_mlp.cpp -cflags "-I./src"
add_files -tb tb/tb_mnist_mlp.cpp -cflags "-I./src -I./tb"

open_solution -reset solution1
set_part {xc7a35tcpg236-1}
create_clock -period 10 -name default

# C simulation (uses test_samples.h exported by python scripts)
csim_design

# Synthesis
csynth_design

# Optional co-simulation (can be slow)
# cosim_design

# Export IP for Vivado
export_design -format ip_catalog -output ./ip_export

exit
