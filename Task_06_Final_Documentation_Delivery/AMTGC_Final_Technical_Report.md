# AMTGC — Final Technical Report
## Adaptive Multi-Junction Traffic Grid Controller using VLSI (Verilog-2001)

---

## 1. Abstract
This report documents the architecture, RTL design, system integration, traffic-adaptive control extension, and simulation-based verification of the **Adaptive Multi-Junction Traffic Grid Controller (AMTGC)**. Implemented strictly in synthesizable IEEE 1364-2001 (Verilog-2001), AMTGC coordinates two 4-way intersections (**Junction A** and **Junction B**) in a single synchronous clock domain with synchronous active-high reset. The system provides mandatory All-Red safety clearance, a shared 2-way round-robin pedestrian arbiter, pipeline-compensated green-wave coordination (`GW_OFFSET = 4` cycles), single-cycle emergency override to All-Red, and bounded runtime traffic-adaptive green timing (`[MIN_GREEN_TIME=4, MAX_GREEN_TIME=20]`). All **9 testbenches** (unit, integration, adaptive, and constrained-random stress) passed **98 / 98 checks** with **0 failures** and **0 safety violations** in Icarus Verilog (`-g2001 -Wall`).

## 2. Introduction
Urban arterial corridors require traffic intersections to operate cooperatively rather than as isolated fixed-time controllers. Uncoordinated controllers increase stop-and-go delays, waste green time on low-demand approaches, and risk starvation when pedestrian crossings compete across adjacent intersections. AMTGC addresses these issues using a modular, parameterized hardware architecture suitable for digital VLSI workflows.

## 3. Problem Statement
Design, integrate, and verify a synthesizable multi-junction Verilog-2001 traffic controller that:
1. Executes safe NS/EW signal sequencing with mandatory non-zero All-Red clearance at two intersections.
2. Coordinates Junction B's NS Green relative to Junction A's NS Green via a green-wave offset.
3. Arbitrates pedestrian crossing requests from both junctions fairly through one shared arbiter.
4. Forces both junctions into All-Red on a single `emergency_override` input within bounded clock cycles.
5. Dynamically adjusts green durations from measured traffic density while strictly enforcing minimum and maximum safety bounds.

## 4. Project Objectives
- **Task 1:** Define the complete system architecture, module interfaces, clocking/reset strategy, and verification plan before writing RTL.
- **Task 2:** Build reusable, parameterized `generic_timer` and `junction_controller` modules with self-checking testbenches.
- **Task 3:** Integrate `amtgc_top`, `ped_arbiter`, and `green_wave_coordinator` using named port mapping only.
- **Task 4:** Add `traffic_density` and `adaptive_timing_controller` without modifying `generic_timer.v` or breaking prior verified baselines.
- **Task 5:** Execute a unified 9-testbench regression including a 100+ transaction pedestrian fairness test and constrained-random stress testing.
- **Task 6:** Deliver complete, reproducible technical documentation, bug log, verification summary, and self-attestation checklist.

## 5. Existing System Limitations
Conventional fixed-time, isolated intersection controllers suffer from:
- Fixed green durations unable to adapt to fluctuating vehicle arrival rates.
- Unsynchronized adjacent intersections causing frequent vehicle stops along arterial corridors.
- Duplicated per-junction pedestrian logic with no global fairness or corridor-wide coordination.
- Hardcoded timing constants limiting hardware reuse across different intersection geometries.

## 6. Proposed AMTGC Architecture
AMTGC uses a strict hierarchical structure operating on a **single clock domain (`clk`)** with a **synchronous active-high reset (`rst`)**. All Task 2 and Task 3 modules remain unmodified; Task 4 extends the system via `traffic_density`, `adaptive_timing_controller`, `junction_controller_adaptive`, and `amtgc_adaptive_top`.

## 7. System Block Diagram & Architecture Flows

### 7.1 Complete AMTGC Adaptive Architecture
```mermaid
flowchart TB
    CLK["clk (Single Clock)"]
    RST["rst (Sync Active-High)"]
    EMG["emergency_override"]
    VP_A["vehicle_pulse_a"]
    VP_B["vehicle_pulse_b"]
    PR_A["ped_req_a"]
    PR_B["ped_req_b"]

    TD["u_traffic_density<br/>(traffic_density)"]
    ATC["u_adaptive_ctrl<br/>(adaptive_timing_controller)"]
    PA["u_ped_arbiter<br/>(ped_arbiter)"]
    GWC["u_gw_coord<br/>(green_wave_coordinator)<br/>+ u_gw_timer (generic_timer)"]
    JA["u_junction_a<br/>(junction_controller_adaptive)<br/>+ u_timer (generic_timer)"]
    JB["u_junction_b<br/>(junction_controller_adaptive)<br/>+ u_timer (generic_timer)"]

    VP_A & VP_B --> TD
    TD -- "density_level_a/b, density_valid" --> ATC
    ATC -- "adaptive_green_time_a" --> JA
    ATC -- "adaptive_green_time_b" --> JB

    PR_A & PR_B --> PA
    PA -- "ped_grant_a" --> JA
    PA -- "ped_grant_b" --> JB
    JA -- "ped_done_a" --> PA
    JB -- "ped_done_b" --> PA

    JA -- "ns_green_a" --> GWC
    GWC -- "jb_green_en" --> JB

    EMG --> PA & GWC & JA & JB
    CLK & RST --> TD & ATC & PA & GWC & JA & JB

    JA --> OUT_A["lights_ns_a[2:0], lights_ew_a[2:0], ped_light_a"]
    JB --> OUT_B["lights_ns_b[2:0], lights_ew_b[2:0], ped_light_b"]
```

### 7.2 Module Hierarchy
```mermaid
flowchart LR
    TOP["amtgc_adaptive_top"] --> TD["u_traffic_density"]
    TOP --> ATC["u_adaptive_ctrl"]
    TOP --> PA["u_ped_arbiter"]
    TOP --> GWC["u_gw_coord"]
    GWC --> GWT["u_gw_timer (generic_timer)"]
    TOP --> JA["u_junction_a (junction_controller_adaptive)"]
    JA --> TA["u_timer (generic_timer)"]
    TOP --> JB["u_junction_b (junction_controller_adaptive)"]
    JB --> TB["u_timer (generic_timer)"]
```

### 7.3 Traffic Signal Control Flow (Moore FSM)
```mermaid
stateDiagram-v2
    [*] --> ST_ALL_RED
    ST_ALL_RED --> ST_PED_PHASE : timer_done & ped_grant & !ped_serviced
    ST_ALL_RED --> ST_NS_GREEN : timer_done & !next_is_ew & ns_green_enable
    ST_ALL_RED --> ST_EW_GREEN : timer_done & next_is_ew
    ST_NS_GREEN --> ST_NS_YELLOW : timer_done
    ST_NS_YELLOW --> ST_ALL_RED : timer_done (next_is_ew<=1)
    ST_EW_GREEN --> ST_EW_YELLOW : timer_done
    ST_EW_YELLOW --> ST_ALL_RED : timer_done (next_is_ew<=0)
    ST_PED_PHASE --> ST_NS_GREEN : timer_done & !next_is_ew & ns_green_enable
    ST_PED_PHASE --> ST_EW_GREEN : timer_done & next_is_ew
    ST_PED_PHASE --> ST_ALL_RED : timer_done & !next_is_ew & !ns_green_enable
```

### 7.4 Pedestrian Arbitration Flow
```mermaid
flowchart LR
    REQ["ped_req_a / ped_req_b"] --> LATCH["1-bit Pending Flags<br/>(coalesce repeats)"]
    LATCH --> IDLE{"Active grant?"}
    IDLE -- No --> RR["Round-Robin Tie-Break<br/>(last_served)"]
    RR --> GRANT["Assert ped_grant_a OR ped_grant_b<br/>(mutually exclusive)"]
    GRANT --> DONE["Wait for ped_done"]
    DONE --> CLR["Clear grant & pending,<br/>update last_served"]
```

### 7.5 Adaptive Timing Flow
```mermaid
flowchart LR
    P["vehicle_pulse_a/b"] --> WIN["16-cycle Saturating<br/>Window Counter"]
    WIN --> CLS["Classify: LOW / MED / HIGH"]
    CLS --> MAP["Map + Clamp to<br/>[MIN=4, MAX=20]"]
    MAP --> SAMP["Sampled ONLY at<br/>Green Phase Entry"]
    SAMP --> TMR["generic_timer.count_target"]
```

### 7.6 Verification Workflow
```mermaid
flowchart LR
    BAT["sim/run_full_regression.bat"] --> COMP["iverilog -g2001 -Wall"]
    COMP --> SIM["vvp (9 Testbenches)"]
    SIM --> MON["Safety, Fairness &<br/>Coverage Monitors"]
    MON --> VCD["9 VCD Waveforms"]
    MON --> REP["Summary: 9/9 PASS<br/>(98/98 checks, 0 errors)"]
```

## 8. Module Descriptions
- **`rtl/generic_timer.v`:** Reusable parameterized timer (`COUNTER_WIDTH=8`). Unmodified across Tasks 2–6.
- **`rtl/junction_controller.v`:** Baseline Task 2 6-state Moore FSM with `emergency_override`, `ped_grant`/`ped_done`, and `ns_green_enable`.
- **`rtl/ped_arbiter.v`:** Shared 2-way round-robin pedestrian arbiter with 1-bit coalescing pending flags.
- **`rtl/green_wave_coordinator.v`:** Reuses `generic_timer` with 2-cycle pipeline compensation for `GW_OFFSET=4`.
- **`rtl/amtgc_top.v`:** Task 3 integrated top-level (legacy fixed-timing baseline).
- **`rtl/traffic_density.v`:** Dual-junction saturating pulse counter and 3-level density classifier (`LOW`/`MEDIUM`/`HIGH`).
- **`rtl/adaptive_timing_controller.v`:** Maps density to green duration with hard `[MIN, MAX]` clamping and `2'b11` fallback.
- **`rtl/junction_controller_adaptive.v`:** Extends baseline FSM with `adaptive_en` and `adaptive_green_time` sampled at Green entry.
- **`rtl/amtgc_adaptive_top.v`:** Complete Task 4/5 adaptive top-level integration.

## 9. Design Methodology
1. Pre-RTL planning contract (Task 1) defining interfaces, clock/reset policy, and verification matrix.
2. Incremental bottom-up verification: unit testbenches → integration testbench → adaptive testbenches → constrained-random stress regression.
3. Strict preservation of verified baselines rather than destructive rewrites.

## 10. RTL Implementation Details
- **Standard:** Synthesizable IEEE 1364-2001 (Verilog-2001); no SystemVerilog-only constructs.
- **Port Connections:** Named port mapping (`.port(sig)`) used everywhere.
- **Assignments:** Nonblocking (`<=`) in sequential `always @(posedge clk)` blocks; blocking (`=`) in combinational `always @(*)` blocks.
- **Safety:** `default` branches in every `case` statement; zero inferred latches; mandatory non-zero `ALL_RED` clearance.

## 11. Adaptive Traffic Timing Mechanism
Each 16-cycle window counts vehicle arrival pulses independently for A and B (saturating at `MAX_COUNT=15`), classifies `LOW` (`0–4` → `6` cyc), `MEDIUM` (`5–10` → `10` cyc), or `HIGH` (`11–15` → `16` cyc), and clamps strictly to `[4, 20]`. Invalid `2'b11` falls back safely to `BASE_GREEN_TIME=10`. `junction_controller_adaptive` samples `adaptive_green_time` only upon entering `ST_NS_GREEN` or `ST_EW_GREEN` to prevent mid-phase glitches.

## 12. Pedestrian Arbitration Mechanism
A single shared `ped_arbiter` enforces mutual exclusion, latches requests into 1-bit pending flags (coalescing repeated presses), absorbs requests arriving during an active service, resolves simultaneous requests via `last_served` round-robin alternation, holds each grant until `ped_done`, and clears/suspends during `emergency_override`.

## 13. Green-Wave Coordination
`green_wave_coordinator` detects the rising edge of `ns_green_a` and reuses `generic_timer` with 2-cycle pipeline compensation (`(GW_OFFSET > 2) ? (GW_OFFSET - 2) : 0`), driving `jb_green_en` so Junction B enters `NS_GREEN` at exact `delta = 4` cycles after Junction A when eligible. When Junction B is not yet ready, mandatory Yellow and `ALL_RED` clearance takes priority.

## 14. Emergency Override
The single system-wide `emergency_override` input has priority over normal FSM sequencing, pedestrian phases, and green-wave coordination. On assertion, both junctions enter `ST_ALL_RED` (`3'b100`, `ped_light = 0`) on the next rising clock edge (`≤ 2` cycles) and `ped_arbiter`/`green_wave_coordinator` clear active outputs. On deassertion, both FSMs restart from `ST_ALL_RED` with freshly initialized timers.

## 15. Verification Methodology
Verification uses self-checking Verilog-2001 testbenches driven on `@(negedge clk)` (eliminating zero-delay sampling races) with continuous safety monitors, `$fatal` failure exit codes, and automated execution through `sim/run_full_regression.bat`.

## 16. Task 2–5 Simulation Results
All **9 / 9 testbenches** passed (**98 / 98 checks**, **0 failed**, **0 safety errors**): see [FINAL_VERIFICATION_SUMMARY.md](FINAL_VERIFICATION_SUMMARY.md).

## 17. Functional Coverage
In `tb_amtgc_stress` (seed `0x5A5A2026`), 15 of 18 defined coverage counters were hit directly (LOW/MED/HIGH density, adaptive ON/OFF, ped req/grant A/B, simultaneous ped, emergency act/rec, mid-op reset, green-wave en=0/1). The 3 defensive paths (`2'b11` invalid density, MIN clamp, MAX clamp) are verified directly in unit testbench `tb_adaptive_timing_controller`.

## 18. Pedestrian Fairness Analysis
In Phase 1 of `tb_amtgc_stress` (**104** completed back-to-back simultaneous transactions): Junction A received **52** services, Junction B received **52** services, **0 alternation violations**, and max observed waits were **22 cycles (A)** and **24 cycles (B)** with **0 simultaneous grants**.

## 19. Limitations
- Functional RTL simulation only — **FPGA synthesis, place-and-route, static timing analysis, and physical hardware testing have NOT been performed**.
- Icarus Verilog `-Wall` emits harmless `no timescale` warnings on RTL files (testbenches define `` `timescale 1ns/1ps ``).
- Fairness results are simulation-based evidence under stated assumptions (bounded emergency duration), not a formal mathematical proof.

## 20. Future Enhancements
- Synthesize on an FPGA board (e.g., Artix-7 / Cyclone IV) and measure LUT/FF utilization and Fmax.
- Extend from 2 junctions to an N×M arterial traffic grid.
- Add formal SystemVerilog Assertions (SVA) or SymbiYosys proofs for mutual exclusion and starvation bounds.
- Add separate independent NS and EW `adaptive_green_time` inputs per junction.

## 21. Conclusion
AMTGC fulfills Tasks 1–6 with a clean, modular, parameterized, and synthesizable Verilog-2001 architecture. Every planned module, safety invariant, green-wave offset, adaptive green-time transition, and 100+ transaction pedestrian fairness test is backed by reproducible Icarus Verilog simulation evidence (**98 / 98 PASS, 0 safety errors**).

## 22. References
1. IEEE Std 1364-2001, *IEEE Standard for Verilog Hardware Description Language*.
2. Icarus Verilog Documentation (`iverilog` / `vvp` 12.x).
3. AMTGC Internal Deliverables: `Task1_AMTGC_Report.pdf`, `Task2_RTL_Implementation_Report.md`, `Task3_System_Integration_Report.md`, `Task4_Traffic_Adaptive_Timing_Report.md`, `Task5_Unified_Verification_Report.md`, `Pedestrian_Fairness_Stress_Report.md`.
