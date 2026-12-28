# AMTGC — Adaptive Multi-Junction Traffic Grid Controller (VLSI)

![Standard](https://img.shields.io/badge/HDL-Verilog--2001-blue)
![Simulator](https://img.shields.io/badge/Simulated%20with-Icarus%20Verilog%2012-success)
![Regression](https://img.shields.io/badge/Regression-9%2F9%20PASS%20(98%2F98%20checks)-brightgreen)
![Safety](https://img.shields.io/badge/Safety%20Errors-0-brightgreen)

A modular, parameterized, synthesizable **Verilog-2001** hardware design for an **Adaptive Multi-Junction Traffic Grid Controller (AMTGC)** coordinating two 4-way traffic intersections (**Junction A** and **Junction B**) in a single synchronous clock domain.

## Project Structure (Task-Wise Organization)
```text
AI-Based-Traffic-Signal-Controller-using-VLSI/
├── Task_01_Architecture_Design/              # Task 1 PDF report & assumptions
├── Task_02_Parameterized_RTL_Design/         # junction_controller.v, TBs, waveforms, report
├── Task_03_System_Integration/               # ped_arbiter.v, green_wave_coordinator.v, amtgc_top.v, TBs, waveforms, report
├── Task_04_Traffic_Adaptive_Timing/          # traffic_density.v, adaptive_timing_controller.v, adaptive top, TBs, waveforms, report
├── Task_05_Unified_Verification_Stress_Testing/  # tb_amtgc_stress.v, run_full_regression.bat, reports, waveform
├── Task_06_Final_Documentation_Delivery/     # Final report, BUG_LOG, self-attestation, verification summary, repro guide
├── shared/rtl/generic_timer.v                # Shared reusable timer RTL (no duplication)
├── sim/                                      # Runtime scratch folder for .vvp binaries & VCD dump output
├── .gitignore
└── README.md
```

## Quick Start — Run Unified Regression
From the repository root:
```bat
Task_05_Unified_Verification_Stress_Testing\sim\run_full_regression.bat
```
Expected result (exit code `0`): **`FINAL REGRESSION SUMMARY: PASSED = 9, FAILED = 0`** (**98 / 98** checks passed, **0** safety errors).

## Verification Results

| # | Testbench | Folder | Passed | Failed | Safety Errors |
| :---: | :--- | :--- | :---: | :---: | :---: |
| 1 | `tb_generic_timer` | `Task_02_Parameterized_RTL_Design` | **18** | **0** | — |
| 2 | `tb_junction_controller` | `Task_02_Parameterized_RTL_Design` | **19** | **0** | **0** |
| 3 | `tb_ped_arbiter` | `Task_03_System_Integration` | **10** | **0** | **0** |
| 4 | `tb_green_wave_coordinator` | `Task_03_System_Integration` | **8** | **0** | **0** |
| 5 | `tb_amtgc_top` | `Task_03_System_Integration` | **7** | **0** | **0** |
| 6 | `tb_traffic_density` | `Task_04_Traffic_Adaptive_Timing` | **10** | **0** | — |
| 7 | `tb_adaptive_timing_controller` | `Task_04_Traffic_Adaptive_Timing` | **9** | **0** | — |
| 8 | `tb_amtgc_adaptive` | `Task_04_Traffic_Adaptive_Timing` | **12** | **0** | **0** |
| 9 | `tb_amtgc_stress` | `Task_05_Unified_Verification_Stress_Testing` | **5** | **0** | **0** |
| — | **TOTAL** | **Tasks 2–5** | **98** | **0** | **0** |

## Documentation Links
- [Final Technical Report](Task_06_Final_Documentation_Delivery/AMTGC_Final_Technical_Report.md)
- [Final Verification Summary](Task_06_Final_Documentation_Delivery/FINAL_VERIFICATION_SUMMARY.md)
- [Bug & Issue Log](Task_06_Final_Documentation_Delivery/BUG_LOG.md)
- [Self-Attestation Checklist](Task_06_Final_Documentation_Delivery/SELF_ATTESTATION_CHECKLIST.md)
- [Reproducibility Guide](Task_06_Final_Documentation_Delivery/REPRODUCIBILITY_GUIDE.md)
- [Task 1 Report PDF](Task_01_Architecture_Design/Task1_AMTGC_Report.pdf) · [Assumptions](Task_01_Architecture_Design/ASSUMPTIONS.md)
- [Task 2 Report](Task_02_Parameterized_RTL_Design/Task2_RTL_Implementation_Report.md) · [Task 3 Report](Task_03_System_Integration/Task3_System_Integration_Report.md) · [Task 4 Report](Task_04_Traffic_Adaptive_Timing/Task4_Traffic_Adaptive_Timing_Report.md)
- [Task 5 Report](Task_05_Unified_Verification_Stress_Testing/Task5_Unified_Verification_Report.md) · [Pedestrian Fairness Report](Task_05_Unified_Verification_Stress_Testing/Pedestrian_Fairness_Stress_Report.md)
