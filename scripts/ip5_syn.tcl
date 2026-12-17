set_device -name GW1NR-9C GW1NR-LV9QN88PC6/I5
add_file ../../rtl/memory/activation_mem.v
add_file ../../rtl/memory/weight_rom.v
add_file ../../testbench/ip5_mem_top.v
set_option -top_module ip5_mem_top
run syn
