# Task 4: Traffic-Adaptive Timing Report — AMTGC

**Project:** Adaptive Multi-Junction Traffic Grid Controller (AMTGC)  
**Standard:** IEEE 1364-2001 (Verilog-2001)  
**Baseline Preserved:** All Task 2 and Task 3 files (`generic_timer.v`, `junction_controller.v`, `ped_arbiter.v`, `green_wave_coordinator.v`, `amtgc_top.v`, and all 5 prior testbenches) remain **100% unmodified**.

---

## 1. Did `generic_timer.v` Require Any Modification?
**No.** `rtl/generic_timer.v` was reused **completely unchanged** across every junction controller and the green-wave coordinator. Because `generic_timer` accepts a dynamic `count_target` input alongside `start`, all adaptive timing computation is performed cleanly outside the timer (inside `traffic_density`, `adaptive_timing_controller`, and `junction_controller_adaptive`).

---

## 2. Task 4 Modules & Interfaces

| Module | File | Purpose |
| :--- | :--- | :--- |
| `traffic_density` | `rtl/traffic_density.v` | Counts `vehicle_pulse_a` / `vehicle_pulse_b` independently over a `WINDOW_CYCLES=16` window with saturating 4-bit counters (`MAX_COUNT=15`). Classifies density as `LOW` (`≤ 4`), `MEDIUM` (`5–10`), or `HIGH` (`> 10`), pulsing `density_valid` at each window rollover. |
| `adaptive_timing_controller` | `rtl/adaptive_timing_controller.v` | Maps density levels to green durations (`LOW=6`, `MEDIUM=10`, `HIGH=16`, invalid `2'b11` fallback=`10`) and strictly clamps outputs to `[MIN_GREEN_TIME=4, MAX_GREEN_TIME=20]`. Updates only when `timing_update_enable` is asserted. |
| `junction_controller_adaptive` | `rtl/junction_controller_adaptive.v` | Backward-compatible extension of Task 2's 6-state Moore FSM adding `adaptive_en` and `adaptive_green_time`. Samples `adaptive_green_time` **at the start of each Green phase** (preventing mid-phase timing glitches). Restores fixed `GREEN_TIME` when `adaptive_en == 0`. |
| `amtgc_adaptive_top` | `rtl/amtgc_adaptive_top.v` | Top-level integrating `traffic_density`, `adaptive_timing_controller`, `ped_arbiter`, `green_wave_coordinator`, and two `junction_controller_adaptive` instances using **named port connections only**. |

### Green-Time Mapping Table
| Density Level | Code | Pulse Count (16-cyc window) | Mapped Green Time | Clamped Range |
| :---: | :---: | :---: | :---: | :---: |
| `LOW` | `2'b00` | `0 – 4` | `6` cycles | `[4, 20]` |
| `MEDIUM` | `2'b01` | `5 – 10` | `10` cycles | `[4, 20]` |
| `HIGH` | `2'b10` | `11 – 15` | `16` cycles | `[4, 20]` |
| Invalid (fallback) | `2'b11` | — | `10` cycles (`BASE_GREEN_TIME`) | `[4, 20]` |

---

## 3. Full 8-Testbench Regression Results (Icarus Verilog `-g2001 -Wall`)

| Testbench | Task | Passed | Failed | Safety Errors | Waveform |
| :--- | :---: | :---: | :---: | :---: | :--- |
| `tb_generic_timer` | Task 2 | **18** | **0** | — | `sim/waveforms/timer_waveform.vcd` |
| `tb_junction_controller` | Task 2 | **19** | **0** | **0** | `sim/waveforms/junction_waveform.vcd` |
| `tb_ped_arbiter` | Task 3 | **10** | **0** | **0** | `sim/waveforms/ped_arbiter_waveform.vcd` |
| `tb_green_wave_coordinator` | Task 3 | **8** | **0** | **0** | `sim/waveforms/green_wave_waveform.vcd` |
| `tb_amtgc_top` | Task 3 | **7** | **0** | **0** | `sim/waveforms/amtgc_top_waveform.vcd` |
| `tb_traffic_density` | Task 4 | **10** | **0** | — | `sim/waveforms/traffic_density_waveform.vcd` |
| `tb_adaptive_timing_controller` | Task 4 | **9** | **0** | — | `sim/waveforms/adaptive_timing_waveform.vcd` |
| `tb_amtgc_adaptive` | Task 4 | **12** | **0** | **0** | `sim/waveforms/amtgc_adaptive_waveform.vcd` |
| **TOTAL** | **2 + 3 + 4** | **93** | **0** | **0** | **8 VCD files** |

### Key Measured Evidence (`tb_amtgc_adaptive`)
- **Adaptive Green-Wave Offset (`T29`):** `tA = 6`, `tB = 10`, **`delta = 4` cycles** (preserved under adaptive control).
- **Dynamic Green Durations:** LOW → `6` cycles (`T22b`), MEDIUM → `10` cycles (`T23b`), HIGH → `16` cycles (`T24b`).
- **Legacy Mode (`T26`):** `adaptive_en = 0` restores fixed `GREEN_TIME = 10`.
- **Clamping (`T16`/`T17`):** Out-of-range `LOW=2` clamped up to `MIN=4`; `HIGH=30` clamped down to `MAX=20`.
- **Pedestrian & Emergency (`T27`/`T28`):** Pedestrian phase and 1-cycle emergency All-Red operate safely with **0 safety violations**.

---

## 4. Testbench Synchronization Fixes During Verification
- `tb_traffic_density.v`: Removed a skipped `posedge` after reset release inside `run_window` so all 16-cycle windows aligned cleanly (`6/4` → **`10/0 PASS`**).
- `tb_amtgc_adaptive.v`: Aligned `apply_density_window` to `win_cnt == 0`, cleared pulses before the extra register cycle, and paused `measurement_enable` while measuring each resulting Green phase (`9/3` → **`12/0 PASS`**). Zero RTL changes were required.

---

## 5. Compilation & Simulation Commands (Task 4)
```bash
iverilog -g2001 -Wall -o sim/traffic_density_test.vvp rtl/traffic_density.v tb/tb_traffic_density.v
vvp sim/traffic_density_test.vvp

iverilog -g2001 -Wall -o sim/adaptive_timing_test.vvp rtl/adaptive_timing_controller.v tb/tb_adaptive_timing_controller.v
vvp sim/adaptive_timing_test.vvp

iverilog -g2001 -Wall -o sim/amtgc_adaptive_test.vvp rtl/generic_timer.v rtl/junction_controller_adaptive.v rtl/ped_arbiter.v rtl/green_wave_coordinator.v rtl/traffic_density.v rtl/adaptive_timing_controller.v rtl/amtgc_adaptive_top.v tb/tb_amtgc_adaptive.v
vvp sim/amtgc_adaptive_test.vvp
```
