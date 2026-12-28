# Task 3: System Integration Report — AMTGC

**Project:** Adaptive Multi-Junction Traffic Grid Controller (AMTGC)  
**Standard:** IEEE 1364-2001 (Verilog-2001)  
**Baseline:** All Task 2 RTL and testbench files were preserved **unchanged** and verified in full regression.

---

## 1. System Architecture & Module Hierarchy

```text
amtgc_top
├── u_ped_arbiter  (ped_arbiter)
├── u_gw_coord     (green_wave_coordinator)
│   └── u_gw_timer (generic_timer)
├── u_junction_a   (junction_controller, GREEN_TIME=10, Master: ns_green_enable=1'b1)
│   └── u_timer    (generic_timer)
└── u_junction_b   (junction_controller, GREEN_TIME=12, Slave: ns_green_enable=jb_green_en)
    └── u_timer    (generic_timer)
```

All module instantiations use **named port connections only** (zero positional port mapping).

---

## 2. Task 3 Module Descriptions & Algorithms

- **`rtl/ped_arbiter.v`:** Shared 2-way Round-Robin arbiter. Uses 1-bit pending flags (`req_pending_a`, `req_pending_b`) and `last_served`. Guarantees mutual exclusion (`!(ped_grant_a && ped_grant_b)`), coalesces repeated requests, absorbs requests arriving during an active grant, holds each grant until `ped_done`, and clears/suspends during `emergency_override`. Never inspects junction internal states.
- **`rtl/green_wave_coordinator.v`:** Reuses `generic_timer` (`u_gw_timer`) with 2-cycle pipeline compensation (`(GW_OFFSET > 2) ? (GW_OFFSET - 2) : 0`) so Junction B enters `NS_GREEN` at exact `GW_OFFSET` cycles after Junction A when eligible. Clears on `rst`, `emergency_override`, and each new rising edge of `ns_green_a`.
- **`rtl/amtgc_top.v`:** Synthesizable top-level structural module wiring both junctions, `ped_arbiter`, and `green_wave_coordinator`, distributing common `clk`, `rst`, and `emergency_override`, and exposing traffic/pedestrian light outputs.

---

## 3. Full Regression Simulation Results (Icarus Verilog `-g2001 -Wall`)

| Testbench | Task | Passed | Failed | Safety Errors | Waveform Output |
| :--- | :---: | :---: | :---: | :---: | :--- |
| `tb_generic_timer` | Task 2 | **18** | **0** | — | `sim/waveforms/timer_waveform.vcd` (11,676 B) |
| `tb_junction_controller` | Task 2 | **19** | **0** | **0** | `sim/waveforms/junction_waveform.vcd` (28,428 B) |
| `tb_ped_arbiter` | Task 3 | **10** | **0** | **0** | `sim/waveforms/ped_arbiter_waveform.vcd` (8,110 B) |
| `tb_green_wave_coordinator` | Task 3 | **8** | **0** | **0** | `sim/waveforms/green_wave_waveform.vcd` (6,486 B) |
| `tb_amtgc_top` | Task 3 | **7** | **0** | **0** | `sim/waveforms/amtgc_top_waveform.vcd` (30,475 B) |
| **Total** | **2 + 3** | **62** | **0** | **0** | **5 VCD files** |

### Key Measured Evidence
- **Green-Wave Offset (`tb_amtgc_top` T02):** `tA = 6`, `tB = 10`, **`delta = 4` clock cycles** (exact match to `GW_OFFSET = 4`).
- **Pedestrian Fairness (`tb_ped_arbiter` T08):** **`A = 6, B = 5, alt_err = 0`** (strict alternation, zero starvation).
- **Integrated Pedestrian Fairness (`tb_amtgc_top` T03):** **`A = 5, B = 5, alt_violations = 0`**.
- **Emergency Override:** Clears `ped_light` and forces both junctions to `ALL_RED` on the next rising clock edge (`≤ 2` cycles).
- **Safety Invariants:** 0 NS/EW conflicts, 0 invalid encodings (no Green+Yellow), 0 simultaneous pedestrian grants, 0 X/Z values after reset, 0 illegal FSM states.

---

## 4. Compilation & Simulation Commands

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
```
*(Note: `green_wave_coordinator.v` reuses `rtl/generic_timer.v`, so `rtl/generic_timer.v` is included in its compile command.)*

ModelSim/QuestaSim script: `vsim -do sim/run_task3.do`

---

## 5. Known Limitations
- `-Wall` emits harmless `no timescale` warnings for RTL files (testbenches define `` `timescale 1ns/1ps ``).
- Adaptive timing (`traffic_density`) is intentionally deferred to Task 4.
