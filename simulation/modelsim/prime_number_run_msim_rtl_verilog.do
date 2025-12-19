transcript on
if {[file exists rtl_work]} {
	vdel -lib rtl_work -all
}
vlib rtl_work
vmap work rtl_work

vlog -vlog01compat -work work +incdir+C:/intelFPGA_lite/18.1/PA1 {C:/intelFPGA_lite/18.1/PA1/ram_128x8_writable.v}
vlog -vlog01compat -work work +incdir+C:/intelFPGA_lite/18.1/PA1 {C:/intelFPGA_lite/18.1/PA1/prime_top_de0_cv.v}
vlog -vlog01compat -work work +incdir+C:/intelFPGA_lite/18.1/PA1 {C:/intelFPGA_lite/18.1/PA1/prime_number_checker.v}

vlog -vlog01compat -work work +incdir+C:/intelFPGA_lite/18.1/PA1 {C:/intelFPGA_lite/18.1/PA1/prime_tb.v}

vsim -t 1ps -L altera_ver -L lpm_ver -L sgate_ver -L altera_mf_ver -L altera_lnsim_ver -L cyclonev_ver -L cyclonev_hssi_ver -L cyclonev_pcie_hip_ver -L rtl_work -L work -voptargs="+acc"  prime_tb,

add wave *
view structure
view signals
run -all
