set_device -name GW1NR-9C GW1NR-LV9QN88PC6/I5
foreach dir {core memory control interfaces} {
    foreach file [glob ../../rtl/$dir/*.v] {add_file $file}
}
add_file ../../boards/tang_nano_9k/tang_top.v
add_file ../../boards/tang_nano_9k/tang.cst
add_file ../../boards/tang_nano_9k/tang.sdc
set_option -top_module tang_top
run all
