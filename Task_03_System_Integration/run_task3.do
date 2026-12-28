#===============================================================================
# ModelSim / QuestaSim Simulation Script — AMTGC Task 3
# Run from project root: vsim -do sim/run_task3.do
#===============================================================================

vlib work
vmap work work

# Compile all Verilog-2001 RTL modules
vlog -work work rtl/generic_timer.v
vlog -work work rtl/junction_controller.v
vlog -work work rtl/ped_arbiter.v
vlog -work work rtl/green_wave_coordinator.v
vlog -work work rtl/amtgc_top.v

# Compile Task 3 Integration Testbench
vlog -work work tb/tb_amtgc_top.v

# Simulate integrated AMTGC system
vsim work.tb_amtgc_top

add wave -divider "Clock, Reset & Emergency"
add wave sim:/tb_amtgc_top/clk
add wave sim:/tb_amtgc_top/rst
add wave sim:/tb_amtgc_top/emergency_override

add wave -divider "Shared Pedestrian Arbiter"
add wave sim:/tb_amtgc_top/ped_req_a
add wave sim:/tb_amtgc_top/ped_req_b
add wave sim:/tb_amtgc_top/dut/ped_grant_a
add wave sim:/tb_amtgc_top/dut/ped_grant_b
add wave sim:/tb_amtgc_top/dut/ped_done_a
add wave sim:/tb_amtgc_top/dut/ped_done_b

add wave -divider "Green-Wave Coordinator"
add wave sim:/tb_amtgc_top/dut/ns_green_a
add wave sim:/tb_amtgc_top/dut/jb_green_en
add wave sim:/tb_amtgc_top/dut/ns_green_b

add wave -divider "Junction A (GREEN=10)"
add wave sim:/tb_amtgc_top/lights_ns_a
add wave sim:/tb_amtgc_top/lights_ew_a
add wave sim:/tb_amtgc_top/ped_light_a

add wave -divider "Junction B (GREEN=12)"
add wave sim:/tb_amtgc_top/lights_ns_b
add wave sim:/tb_amtgc_top/lights_ew_b
add wave sim:/tb_amtgc_top/ped_light_b

run -all
wave zoom full
