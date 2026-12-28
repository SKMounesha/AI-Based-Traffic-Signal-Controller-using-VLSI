<div align="center">

# Adaptive Multi-Junction Traffic Grid Controller (AMTGC)

**Parameterized, Safety-Critical Verilog-2001 RTL Architecture for Coordinated 4-Way Intersections**

![HDL](https://img.shields.io/badge/HDL-Verilog--2001-1e3a5f?style=flat-square)
![Simulator](https://img.shields.io/badge/Simulator-Icarus%20Verilog%2012-0284c7?style=flat-square)
![Regression](https://img.shields.io/badge/Regression-9%2F9%20PASS%20(98%2F98%20checks)-16a34a?style=flat-square)
![Safety](https://img.shields.io/badge/Safety%20Violations-0-16a34a?style=flat-square)
![Fairness](https://img.shields.io/badge/Pedestrian%20Fairness-104%20Services%20(52%3A52)-0284c7?style=flat-square)

[Technical Report](Task_06_Final_Documentation_Delivery/AMTGC_Final_Technical_Report.md) • [Verification Summary](Task_06_Final_Documentation_Delivery/FINAL_VERIFICATION_SUMMARY.md) • [Bug Log](Task_06_Final_Documentation_Delivery/BUG_LOG.md) • [Reproducibility Guide](Task_06_Final_Documentation_Delivery/REPRODUCIBILITY_GUIDE.md) • [Task 1 PDF](Task_01_Architecture_Design/Task1_AMTGC_Report.pdf)

</div>

---

## Overview

The **Adaptive Multi-Junction Traffic Grid Controller (AMTGC)** is a modular, synthesizable **IEEE 1364-2001 (Verilog-2001)** digital system that coordinates two 4-way traffic intersections (**Junction A** and **Junction B**) in a single synchronous clock domain with synchronous active-high reset.

Unlike isolated fixed-time controllers, AMTGC integrates **green-wave corridor synchronization**, a **shared starvation-free pedestrian arbiter**, a **single-cycle emergency All-Red override**, and **runtime traffic-adaptive green timing** bounded by strict minimum and maximum safety limits.

> **Verification Scope Note:** All metrics in this repository come from functional RTL simulation in **Icarus Verilog 12** (`-g2001 -Wall`). FPGA synthesis, static timing analysis, and physical hardware deployment are out of scope and have not been performed.

---

## Key Features

| Capability | Design Highlight | Verified Evidence |
| :--- | :--- | :--- |
| **Parameterized RTL Reuse** | Standalone `generic_timer.v` reused **unmodified** across both junctions and the green-wave coordinator | `tb_generic_timer`: **18/18 PASS** |
| **Safety-First Moore FSM** | 6-state FSM (`ALL_RED`, `NS_GREEN`, `NS_YELLOW`, `EW_GREEN`, `EW_YELLOW`, `PED_PHASE`) with mandatory non-zero All-Red clearance | `tb_junction_controller`: **19/19 PASS**, `0` safety errors |
| **Shared Pedestrian Arbiter** | 2-way round-robin (`last_served`) with 1-bit coalescing pending flags and strict mutual exclusion | **104** completed services (`A=52, B=52`), **`0`** alternation violations |
| **Green-Wave Coordination** | Pipeline-compensated offset (`GW_OFFSET = 4`) aligning Junction B `NS_GREEN` after Junction A when eligible | Measured `tA=6, tB=10, delta=4 cycles` |
| **Emergency Override** | Single system-wide `emergency_override` forces both junctions to `ALL_RED` and clears `ped_light` on next rising edge | Verified across Green, Yellow, and Ped phases (`≤ 2` cycles) |
| **Traffic-Adaptive Timing** | Saturating 16-cycle pulse counters classify `LOW`/`MEDIUM`/`HIGH` demand into clamped `[4, 20]` green durations | `LOW→6`, `MEDIUM→10`, `HIGH→16`, `adaptive_en=0→10` |

---

## System Architecture

```mermaid
flowchart TB
    CLK["clk (Single Clock Domain)"]
    RST["rst (Synchronous Active-High)"]
    EMG["emergency_override"]

    subgraph TOP["amtgc_adaptive_top"]
        direction TB
        TD["u_traffic_density<br/>(16-Cycle Saturating Pulse Counter)"]
        ATC["u_adaptive_ctrl<br/>(LOW/MED/HIGH -> Clamped Green)"]
        PA["u_ped_arbiter<br/>(Shared 2-Way Round-Robin)"]
        GWC["u_gw_coord<br/>(generic_timer, GW_OFFSET=4)"]
        JA["u_junction_a<br/>(Master Moore FSM + generic_timer)"]
        JB["u_junction_b<br/>(Slave Moore FSM + generic_timer)"]

        TD -- "density_level_a/b, density_valid" --> ATC
        ATC -- "adaptive_green_time_a" --> JA
        ATC -- "adaptive_green_time_b" --> JB
        PA -- "ped_grant_a / ped_grant_b" --> JA & JB
        JA -- "ped_done_a" --> PA
        JB -- "ped_done_b" --> PA
        JA -- "ns_green_a" --> GWC
        GWC -- "jb_green_en" --> JB
    end

    VP["vehicle_pulse_a / vehicle_pulse_b"] --> TD
    PR["ped_req_a / ped_req_b"] --> PA
    CLK & RST & EMG --> TOP
    JA --> OUTA["lights_ns_a[2:0], lights_ew_a[2:0], ped_light_a"]
    JB --> OUTB["lights_ns_b[2:0], lights_ew_b[2:0], ped_light_b"]
```

### Design Rules Enforced
- Strict **Verilog-2001** synthesizable RTL (`<=` sequential, `=` combinational, `default` in every `case`, zero inferred latches).
- **Named port mapping** (`.port(signal)`) across every module instantiation.
- **No magic timing numbers** inside FSM logic — all durations and bounds are parameterized.
- All stimulus in testbenches driven on `@(negedge clk)` to avoid zero-delay sampling races.

---

## Verification Results

Executed via **`Task_05_Unified_Verification_Stress_Testing\sim\run_full_regression.bat`** using Icarus Verilog (`-g2001 -Wall`, exit code **`0`**):

| # | Testbench | Task | Checks Passed | Failed | Safety Errors | Waveform |
| :---: | :--- | :---: | :---: | :---: | :---: | :--- |
| 1 | `tb_generic_timer` | Task 2 | **18** | 0 | — | `timer_waveform.vcd` |
| 2 | `tb_junction_controller` | Task 2 | **19** | 0 | **0** | `junction_waveform.vcd` |
| 3 | `tb_ped_arbiter` | Task 3 | **10** | 0 | **0** | `ped_arbiter_waveform.vcd` |
| 4 | `tb_green_wave_coordinator` | Task 3 | **8** | 0 | **0** | `green_wave_waveform.vcd` |
| 5 | `tb_amtgc_top` | Task 3 | **7** | 0 | **0** | `amtgc_top_waveform.vcd` |
| 6 | `tb_traffic_density` | Task 4 | **10** | 0 | — | `traffic_density_waveform.vcd` |
| 7 | `tb_adaptive_timing_controller` | Task 4 | **9** | 0 | — | `adaptive_timing_waveform.vcd` |
| 8 | `tb_amtgc_adaptive` | Task 4 | **12** | 0 | **0** | `amtgc_adaptive_waveform.vcd` |
| 9 | `tb_amtgc_stress` | Task 5 | **5** | 0 | **0** | `amtgc_stress_waveform.vcd` |
| — | **TOTAL** | **Tasks 2–5** | **98** | **0** | **0** | **9 VCD files** |

### Pedestrian Fairness Stress Test (`tb_amtgc_stress`, Seed: `0x5A5A2026`)

| Metric | Junction A | Junction B | Overall |
| :--- | :---: | :---: | :---: |
| Accepted Grants (`ped_grant`) | **52** | **52** | **104** |
| Completed Services (`ped_done`) | **52** | **52** | **104** |
| Max Observed Wait | **22 cycles** | **24 cycles** | Bounded |
| Alternation Violations | — | — | **0** |
| Simultaneous Grants | — | — | **0** |

> *Coverage note:* 15 of 18 functional coverage counters were hit directly in the integrated stress run; the 3 defensive paths (`2'b11` invalid density fallback, `MIN` clamp, and `MAX` clamp) are verified directly in unit testbench `tb_adaptive_timing_controller`.

---

## Quick Start

### Prerequisites
- [Icarus Verilog](https://bleyer.org/icarus/) 12.x (`C:\iverilog\bin\iverilog.exe` and `vvp.exe`)
- [GTKWave](https://gtkwave.sourceforge.net/) *(optional, for viewing `.vcd` waveforms)*
- ModelSim / QuestaSim *(optional, `.do` scripts provided for Tasks 2 & 3)*

### Run the Full 9-Testbench Regression
From the repository root:
```bat
Task_05_Unified_Verification_Stress_Testing\sim\run_full_regression.bat
```
Expected summary (exit code `0`):
```text
FINAL REGRESSION SUMMARY: PASSED = 9, FAILED = 0
```

### Inspect Waveforms
```bash
gtkwave Task_04_Traffic_Adaptive_Timing/waveforms/amtgc_adaptive_waveform.vcd
gtkwave Task_05_Unified_Verification_Stress_Testing/waveforms/amtgc_stress_waveform.vcd
```

---

## Repository Structure

```text
AI-Based-Traffic-Signal-Controller-using-VLSI/
├── Task_01_Architecture_Design/                 # Task 1 PDF report & engineering assumptions
├── Task_02_Parameterized_RTL_Design/            # junction_controller.v, TBs, ModelSim .do, waveforms, report
├── Task_03_System_Integration/                  # ped_arbiter.v, green_wave_coordinator.v, amtgc_top.v, TBs, waveforms, report
├── Task_04_Traffic_Adaptive_Timing/             # traffic_density.v, adaptive_timing_controller.v, adaptive top, TBs, waveforms, report
├── Task_05_Unified_Verification_Stress_Testing/ # tb_amtgc_stress.v, run_full_regression.bat, reports, waveform
├── Task_06_Final_Documentation_Delivery/        # Final report, BUG_LOG, self-attestation, verification summary, repro guide
├── shared/
│   └── rtl/
│       └── generic_timer.v                      # Shared reusable timer RTL (single source, no duplication)
├── .gitignore
└── README.md
```

---

## Documentation Index

| Document | Description |
| :--- | :--- |
| [AMTGC_Final_Technical_Report.md](Task_06_Final_Documentation_Delivery/AMTGC_Final_Technical_Report.md) | Complete 22-section engineering report with 6 Mermaid diagrams |
| [FINAL_VERIFICATION_SUMMARY.md](Task_06_Final_Documentation_Delivery/FINAL_VERIFICATION_SUMMARY.md) | Consolidated 9-testbench results, fairness stats, and coverage split |
| [BUG_LOG.md](Task_06_Final_Documentation_Delivery/BUG_LOG.md) | Honest record of all 7 resolved issues (`BUG-01` – `BUG-07`) |
| [SELF_ATTESTATION_CHECKLIST.md](Task_06_Final_Documentation_Delivery/SELF_ATTESTATION_CHECKLIST.md) | Evidence-backed requirement checklist (`PASS` / `NOT VERIFIED` / `N/A`) |
| [REPRODUCIBILITY_GUIDE.md](Task_06_Final_Documentation_Delivery/REPRODUCIBILITY_GUIDE.md) | Tool setup, per-testbench commands, waveform & seed guide |
| [Task1_AMTGC_Report.pdf](Task_01_Architecture_Design/Task1_AMTGC_Report.pdf) | Pre-RTL System Architecture Plan (PDF) |
| [Task2_RTL_Implementation_Report.md](Task_02_Parameterized_RTL_Design/Task2_RTL_Implementation_Report.md) | Parameterized RTL module design & verification report |
| [Task3_System_Integration_Report.md](Task_03_System_Integration/Task3_System_Integration_Report.md) | Multi-junction integration, green-wave & arbiter report |
| [Task4_Traffic_Adaptive_Timing_Report.md](Task_04_Traffic_Adaptive_Timing/Task4_Traffic_Adaptive_Timing_Report.md) | Adaptive timing controller, clamping & regression report |
| [Task5_Unified_Verification_Report.md](Task_05_Unified_Verification_Stress_Testing/Task5_Unified_Verification_Report.md) | Constrained-random stress test & coverage report |
| [Pedestrian_Fairness_Stress_Report.md](Task_05_Unified_Verification_Stress_Testing/Pedestrian_Fairness_Stress_Report.md) | 104-transaction round-robin fairness analysis |

---

## Limitations & Future Work

- **Limitations:** Functional simulation only (no FPGA synthesis, place-and-route, STA, or hardware testing); fairness bounds are simulation-based evidence under finite emergency durations rather than formal proofs; `-Wall` reports harmless `no timescale` warnings on RTL files.
- **Future Enhancements:** FPGA synthesis and timing closure, scaling to an N×M traffic grid, formal SVA proofs for mutual exclusion and starvation freedom, and independent NS/EW adaptive green durations.

---

<div align="center">

**Author:** [SKMounesha](https://github.com/SKMounesha) &nbsp;|&nbsp; **Standard:** IEEE 1364-2001 (Verilog-2001)

</div>
