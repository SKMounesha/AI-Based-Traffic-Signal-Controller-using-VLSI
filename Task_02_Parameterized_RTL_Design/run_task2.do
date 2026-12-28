#===============================================================================
# ModelSim / QuestaSim Simulation Script — AMTGC Task 2
# Run from project root: vsim -do sim/run_task2.do
#===============================================================================

vlib work
vmap work work

# Compile Verilog-2001 RTL modules
vlog -work work rtl/generic_timer.v
vlog -work work rtl/junction_controller.v

# Compile Task 2 Self-Checking Testbenches
vlog -work work tb/tb_generic_timer.v
vlog -work work tb/tb_junction_controller.v

# 1. Run generic_timer self-checking verification
vsim -c work.tb_generic_timer -do "run -all; quit -f"

# 2. Run junction_controller verification and open waveform view
vsim work.tb_junction_controller
add wave -divider "Clock, Reset & Emergency"
add wave sim:/tb_junction_controller/clk
add wave sim:/tb_junction_controller/rst
add wave sim:/tb_junction_controller/emergency_override

add wave -divider "Junction A (GREEN=10, YELLOW=3, RED=2, PED=5)"
add wave sim:/tb_junction_controller/u_junc_a/state
add wave sim:/tb_junction_controller/u_junc_a/timer_start
add wave sim:/tb_junction_controller/u_junc_a/count_target
add wave sim:/tb_junction_controller/u_junc_a/timer_done
add wave sim:/tb_junction_controller/u_junc_a/u_timer/counter
add wave sim:/tb_junction_controller/lights_ns_a
add wave sim:/tb_junction_controller/lights_ew_a
add wave sim:/tb_junction_controller/ped_grant_a
add wave sim:/tb_junction_controller/ped_light_a
add wave sim:/tb_junction_controller/ped_done_a
add wave sim:/tb_junction_controller/ns_green_a

add wave -divider "Junction B (GREEN=12, YELLOW=3, RED=2, PED=5)"
add wave sim:/tb_junction_controller/ns_green_enable_b
add wave sim:/tb_junction_controller/u_junc_b/state
add wave sim:/tb_junction_controller/u_junc_b/timer_done
add wave sim:/tb_junction_controller/lights_ns_b
add wave sim:/tb_junction_controller/lights_ew_b
add wave sim:/tb_junction_controller/ped_grant_b
add wave sim:/tb_junction_controller/ped_light_b
add wave sim:/tb_junction_controller/ped_done_b
add wave sim:/tb_junction_controller/ns_green_b

run -all
wave zoom full
