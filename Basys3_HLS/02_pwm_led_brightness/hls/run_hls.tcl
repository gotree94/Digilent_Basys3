open_project -reset pwm_led_hls
set_top pwm_led
add_files pwm_led.cpp
add_files -tb tb_pwm_led.cpp

open_solution -reset solution1
set_part {xc7a35tcpg236-1}
create_clock -period 10 -name default

csim_design
csynth_design
export_design -format ip_catalog -output ./ip_export
exit
