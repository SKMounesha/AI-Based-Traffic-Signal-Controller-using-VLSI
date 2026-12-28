# Final Verification Summary — AMTGC

**Simulator:** Icarus Verilog (`C:\iverilog\bin\iverilog.exe -g2001 -Wall`)  
**Runner:** `sim/run_full_regression.bat`  
**Overall Result:** **9 / 9 Testbenches PASSED · 98 / 98 Individual Checks PASSED · 0 Failed · 0 Safety Errors**

## Individual Testbench Results

| # | Testbench | Scope | Passed | Failed | Safety Errors | VCD Waveform |
| :---: | :--- | :--- | :---: | :---: | :---: | :--- |
| 1 | `tb_generic_timer` | Task 2 (Unit) | **18** | **0** | — | `sim/waveforms/timer_waveform.vcd` |
| 2 | `tb_junction_controller` | Task 2 (Unit) | **19** | **0** | **0** | `sim/waveforms/junction_waveform.vcd` |
| 3 | `tb_ped_arbiter` | Task 3 (Unit) | **10** | **0** | **0** | `sim/waveforms/ped_arbiter_waveform.vcd` |
| 4 | `tb_green_wave_coordinator` | Task 3 (Unit) | **8** | **0** | **0** | `sim/waveforms/green_wave_waveform.vcd` |
| 5 | `tb_amtgc_top` | Task 3 (Integration) | **7** | **0** | **0** | `sim/waveforms/amtgc_top_waveform.vcd` |
| 6 | `tb_traffic_density` | Task 4 (Unit) | **10** | **0** | — | `sim/waveforms/traffic_density_waveform.vcd` |
| 7 | `tb_adaptive_timing_controller` | Task 4 (Unit) | **9** | **0** | — | `sim/waveforms/adaptive_timing_waveform.vcd` |
| 8 | `tb_amtgc_adaptive` | Task 4 (Integration) | **12** | **0** | **0** | `sim/waveforms/amtgc_adaptive_waveform.vcd` |
| 9 | `tb_amtgc_stress` | Task 5 (Stress/Fairness) | **5** | **0** | **0** | `sim/waveforms/amtgc_stress_waveform.vcd` |
| — | **TOTAL** | **Tasks 2–5** | **98** | **0** | **0** | **9 VCD files** |

## Pedestrian Fairness Stress Summary (`tb_amtgc_stress`, Seed `0x5A5A2026`)
- **Completed Services:** Junction A = **52**, Junction B = **52**, Total = **104**
- **Alternation Violations:** **0**
- **Maximum Observed Wait:** Junction A = **22 cycles**, Junction B = **24 cycles**
- **Simultaneous Grants:** **0**

## Coverage Distinction
- **Integrated Stress Coverage (`tb_amtgc_stress`):** 15 of 18 counters hit directly (LOW=1432, MED=2721, HIGH=223, Adaptive ON=3302/OFF=125, Simultaneous Ped=1433, Emergency Act/Rec=7/7, Mid-Op Resets=2, Green-Wave en=1/0 = 3167/260).
- **Unit-Test-Only Defensive Paths (`tb_adaptive_timing_controller`):** Invalid density fallback `2'b11` (T20), `MIN_GREEN_TIME` clamp (T16), and `MAX_GREEN_TIME` clamp (T17).
