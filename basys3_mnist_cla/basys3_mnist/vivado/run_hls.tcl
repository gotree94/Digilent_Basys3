# 선택 사항: GUI 대신 명령줄로 HLS 실행.  프로젝트 최상위 폴더에서
#   vitis_hls -f vivado/run_hls.tcl
open_project -reset build/hls_mnist
set_top mnist_ip
add_files src/mnist_ip.c
add_files src/mnist_core.c
add_files -tb src/tb_mnist_ip.c
open_solution -reset solution1 -flow_target vivado
set_part {xc7a35tcpg236-1}
create_clock -period 10 -name default
csim_design
csynth_design
cosim_design
export_design -format ip_catalog
exit
