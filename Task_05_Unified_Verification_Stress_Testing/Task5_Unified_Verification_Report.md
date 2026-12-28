# Task 5: Unified Self-Checking Verification Report — AMTGC

**Project:** Adaptive Multi-Junction Traffic Grid Controller (AMTGC)  
**Simulator:** Icarus Verilog (`C:\iverilog\bin\iverilog.exe -g2001 -Wall`)  
**Regression Runner:** `sim/run_full_regression.bat`  
**Random Seed:** `0x5A5A2026` (deterministic Verilog-2001 `$random(seed)`)  
**Baseline Preserved:** All Task 2, Task 3, and Task 4 RTL modules and all 8 original testbenches remain **100% unmodified**.

---

## 1. Unified 9-Testbench Regression Results

| # | Testbench | Task | Passed | Failed | Safety Errors | Waveform |
| :---: | :--- | :---: | :---: | :---: | :---: | :--- |
| 1 | `tb_generic_timer` | Task 2 | **18** | **0** | — | `sim/waveforms/timer_waveform.vcd` |
| 2 | `tb_junction_controller` | Task 2 | **19** | **0** | **0** | `sim/waveforms/junction_waveform.vcd` |
| 3 | `tb_ped_arbiter` | Task 3 | **10** | **0** | **0** | `sim/waveforms/ped_arbiter_waveform.vcd` |
| 4 | `tb_green_wave_coordinator` | Task 3 | **8** | **0** | **0** | `sim/waveforms/green_wave_waveform.vcd` |
| 5 | `tb_amtgc_top` | Task 3 | **7** | **0** | **0** | `sim/waveforms/amtgc_top_waveform.vcd` |
| 6 | `tb_traffic_density` | Task 4 | **10** | **0** | — | `sim/waveforms/traffic_density_waveform.vcd` |
| 7 | `tb_adaptive_timing_controller` | Task 4 | **9** | **0** | — | `sim/waveforms/adaptive_timing_waveform.vcd` |
| 8 | `tb_amtgc_adaptive` | Task 4 | **12** | **0** | **0** | `sim/waveforms/amtgc_adaptive_waveform.vcd` |
| 9 | `tb_amtgc_stress` | Task 5 | **5** | **0** | **0** | `sim/waveforms/amtgc_stress_waveform.vcd` |
| — | **TOTAL** | **2–5** | **98** | **0** | **0** | **9 VCD files** |

**Suite Exit Status:** `PASSED = 9, FAILED = 0` (`exit code 0`).

---

## 2. Functional Coverage Counters (`tb_amtgc_stress`)

| Coverage Item | Count | Notes |
| :--- | :---: | :--- |
| LOW density cycles | **1,432** | Covered |
| MEDIUM density cycles | **2,721** | Covered |
| HIGH density cycles | **223** | Covered |
| INVALID density cycles (`2'b11`) | **0** | Unreachable in normal `amtgc_adaptive_top` (`traffic_density` outputs only `00/01/10`); **covered directly in `tb_adaptive_timing_controller` T20** |
| Adaptive ENABLED cycles | **3,302** | Covered |
| Adaptive DISABLED cycles | **125** | Covered |
| MIN green clamp cycles (`4`) | **0** | Default top-level `LOW_GREEN_TIME=6 > MIN=4`; **covered directly in `tb_adaptive_timing_controller` T16** |
| MAX green clamp cycles (`20`) | **0** | Default top-level `HIGH_GREEN_TIME=16 < MAX=20`; **covered directly in `tb_adaptive_timing_controller` T17** |
| Ped req A edges | **125** | Covered |
| Ped req B edges | **125** | Covered |
| Simultaneous ped cycles | **1,433** | Covered |
| Ped grants A | **110** | Covered |
| Ped grants B | **105** | Covered |
| Emergency activations | **7** | Covered |
| Emergency recoveries | **7** | Covered |
| Mid-operation resets | **2** | Covered (`cyc=500`, `cyc=1250`) |
| Green-wave `jb_green_en=1` cycles | **3,167** | Covered |
| Green-wave `jb_green_en=0` cycles | **260** | Covered |

*(Honest coverage note: 15 of 18 counters hit directly in `tb_amtgc_stress`; the remaining 3 defensive paths — invalid density `2'b11`, MIN clamp, and MAX clamp — are verified in unit testbench `tb_adaptive_timing_controller`.)*

---

## 3. Safety Monitor Results
Across the entire **3,431-cycle** stress run (104 pedestrian transactions + 2,000 constrained-random cycles + 7 emergency activations/recoveries + 2 mid-op resets):
- NS/EW simultaneous green/yellow conflicts: **0**
- Illegal light encodings: **0**
- X/Z values on traffic outputs after reset: **0**
- Illegal FSM states: **0**
- Simultaneous pedestrian grants (`ped_grant_a && ped_grant_b`): **0**
- `ped_light` asserted outside All-Red: **0**
- Adaptive green duration outside `[MIN_GREEN_TIME=4, MAX_GREEN_TIME=20]`: **0**

---

## 4. How to Reproduce
From the repository root:
```bat
sim\run_full_regression.bat
```

## 5. Known Limitations
- `-Wall` emits harmless `Some modules have no timescale` warnings on RTL files (all testbenches define `` `timescale 1ns/1ps ``).
- Fairness metrics represent **simulation-based evidence** under stated operating assumptions (emergency override does not stay permanently asserted), not a formal mathematical proof.
