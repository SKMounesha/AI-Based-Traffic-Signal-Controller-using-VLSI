# Reproducibility Guide — AMTGC

## 1. Required Tools
- **Icarus Verilog** (`iverilog` and `vvp`, verified at `C:\iverilog\bin\iverilog.exe`, version 12.x).
- **GTKWave** (optional, to visually inspect `.vcd` waveform files).
- **ModelSim / QuestaSim** (optional, scripts `sim/run_task2.do` and `sim/run_task3.do` provided).

## 2. Installing Icarus Verilog on Windows
Download and install from `https://bleyer.org/icarus/` (or `winget install --id Icarus.Verilog --exact`), checking **"Add executable folder(s) to the user PATH"**.

## 3. Running the Unified Regression (Recommended)
From the repository root (`AI-Based-Traffic-Signal-Controller-using-VLSI`):
```bat
sim\run_full_regression.bat
```
Expected final line (exit code `0`):
```text
FINAL REGRESSION SUMMARY: PASSED = 9, FAILED = 0
```

## 4. Running Individual Testbenches
```bash
iverilog -g2001 -Wall -o sim/timer_test.vvp rtl/generic_timer.v tb/tb_generic_timer.v
vvp sim/timer_test.vvp

iverilog -g2001 -Wall -o sim/junction_test.vvp rtl/generic_timer.v rtl/junction_controller.v tb/tb_junction_controller.v
vvp sim/junction_test.vvp

iverilog -g2001 -Wall -o sim/ped_arbiter_test.vvp rtl/ped_arbiter.v tb/tb_ped_arbiter.v
vvp sim/ped_arbiter_test.vvp

iverilog -g2001 -Wall -o sim/green_wave_test.vvp rtl/generic_timer.v rtl/green_wave_coordinator.v tb/tb_green_wave_coordinator.v
vvp sim/green_wave_test.vvp

iverilog -g2001 -Wall -o sim/amtgc_top_test.vvp rtl/generic_timer.v rtl/junction_controller.v rtl/ped_arbiter.v rtl/green_wave_coordinator.v rtl/amtgc_top.v tb/tb_amtgc_top.v
vvp sim/amtgc_top_test.vvp

iverilog -g2001 -Wall -o sim/traffic_density_test.vvp rtl/traffic_density.v tb/tb_traffic_density.v
vvp sim/traffic_density_test.vvp

iverilog -g2001 -Wall -o sim/adaptive_timing_test.vvp rtl/adaptive_timing_controller.v tb/tb_adaptive_timing_controller.v
vvp sim/adaptive_timing_test.vvp

iverilog -g2001 -Wall -o sim/amtgc_adaptive_test.vvp rtl/generic_timer.v rtl/junction_controller_adaptive.v rtl/ped_arbiter.v rtl/green_wave_coordinator.v rtl/traffic_density.v rtl/adaptive_timing_controller.v rtl/amtgc_adaptive_top.v tb/tb_amtgc_adaptive.v
vvp sim/amtgc_adaptive_test.vvp

iverilog -g2001 -Wall -o sim/amtgc_stress_test.vvp rtl/generic_timer.v rtl/junction_controller_adaptive.v rtl/ped_arbiter.v rtl/green_wave_coordinator.v rtl/traffic_density.v rtl/adaptive_timing_controller.v rtl/amtgc_adaptive_top.v tb/tb_amtgc_stress.v
vvp sim/amtgc_stress_test.vvp
```

## 5. Opening Waveforms
Open any `.vcd` file under `sim/waveforms/` with GTKWave:
```bash
gtkwave sim/waveforms/amtgc_adaptive_waveform.vcd
gtkwave sim/waveforms/amtgc_stress_waveform.vcd
```

## 6. Reproducing / Changing the Random Seed
In `tb/tb_amtgc_stress.v`, the seed is defined by:
```verilog
localparam SEED_INIT = 32'h5A5A2026;
```
Change `SEED_INIT` and re-compile `tb_amtgc_stress.v` to explore alternate constrained-random stimulus sequences.
