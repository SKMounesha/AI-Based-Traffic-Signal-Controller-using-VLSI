# Self-Attestation Checklist — AMTGC Project

Status legend: **PASS** (supported by repository files/simulation evidence) · **NOT VERIFIED** · **NOT APPLICABLE**

| Category | Requirement | Status | Evidence |
| :--- | :--- | :---: | :--- |
| **RTL Implementation** | All modules written in synthesizable Verilog-2001 (`-g2001`) | **PASS** | `rtl/*.v` compiled cleanly with `iverilog -g2001 -Wall` |
| **RTL Implementation** | Named port connections used across instantiations | **PASS** | `junction_controller.v`, `green_wave_coordinator.v`, `amtgc_top.v`, `amtgc_adaptive_top.v` |
| **Parameterization** | Reusable `generic_timer` unmodified in Task 4 | **PASS** | `rtl/generic_timer.v` untouched across Tasks 2–6 |
| **Parameterization** | Junction A & B instantiated with different `GREEN_TIME` (`10` vs `12`) | **PASS** | `tb_junction_controller.v` T08a/T08b, `amtgc_top.v` |
| **Reset Behavior** | Single clock domain & synchronous active-high reset | **PASS** | Verified in all 9 testbenches including mid-operation resets |
| **Traffic Safety** | Zero NS/EW simultaneous green/yellow conflicts | **PASS** | 0 safety errors across all 9 testbenches |
| **Traffic Safety** | Mandatory non-zero All-Red clearance interval | **PASS** | `P_RED_TIME = (RED_TIME > 0) ? RED_TIME : 1` + monitors |
| **Pedestrian Arbitration** | Shared 2-way round-robin arbiter, mutual exclusion | **PASS** | `tb_ped_arbiter` (10/10), `tb_amtgc_stress` (0 simultaneous grants) |
| **Pedestrian Arbitration** | 100+ simultaneous completed transactions | **PASS** | `tb_amtgc_stress`: `A=52, B=52, Total=104, alt_violations=0` |
| **Emergency Override** | Single input forces All-Red in ≤ 2 cycles & restarts safely | **PASS** | `tb_junction_controller` T14–T17, `tb_amtgc_top` T04–T05, `tb_amtgc_stress` (7 act/rec) |
| **Green-Wave** | Measured offset `GW_OFFSET = 4 ± 1` cycles | **PASS** | `tb_amtgc_top` T02 (`delta=4`), `tb_amtgc_adaptive` T29 (`delta=4`) |
| **Adaptive Timing** | Dynamic LOW/MED/HIGH durations + hard `[MIN, MAX]` clamping | **PASS** | `tb_traffic_density` (10/10), `tb_adaptive_timing_controller` (9/9), `tb_amtgc_adaptive` (12/12) |
| **Regression Testing** | Unified runner executes all 9 testbenches with exit code check | **PASS** | `sim/run_full_regression.bat` → `9/9 PASS` (`98/98` checks) |
| **Waveform Generation** | VCD waveform files generated for every testbench | **PASS** | 9 `.vcd` files in `sim/waveforms/` |
| **Documentation** | Task 1–6 reports, Bug Log, Reproducibility Guide, README | **PASS** | All files present in `docs/` and root `README.md` |
| **Reproducibility** | Reproducible random seed logged (`0x5A5A2026`) | **PASS** | `tb_amtgc_stress.v` & `Task5_Unified_Verification_Report.md` |
| **ModelSim GUI Run** | `.do` scripts provided; ModelSim execution not run locally | **NOT VERIFIED** | `sim/run_task2.do` & `sim/run_task3.do` ready (ModelSim not installed) |
| **FPGA Synthesis / HW** | FPGA synthesis, STA, physical board testing, deployment | **NOT APPLICABLE** | Out of scope; simulation-only project |
