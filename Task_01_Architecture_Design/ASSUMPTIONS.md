# Engineering Assumptions — AMTGC Project

This document records the architectural and simulation assumptions established during **Task 1** before RTL development begins.

1. **Time-Unit Scaling for Simulation:**
   - In real-world hardware, traffic signal phases last tens of seconds (e.g., 30 s green at 50 MHz = $1.5 \times 10^9$ clock cycles).
   - For functional RTL verification in ModelSim, phase durations (`GREEN_TIME`, `YELLOW_TIME`, `RED_TIME`, `PED_TIME`, `GW_OFFSET`) are parameterized in **clock cycles** (e.g., 10, 3, 2, 5, 4 cycles) so full multi-cycle and 100+ request fairness tests complete in microseconds of simulation time. Because all timings are parameterized, scaling to real-world clock frequencies requires only changing top-level parameter values and `COUNTER_WIDTH`.

2. **Signal Encoding:**
   - Traffic light outputs (`lights_ns`, `lights_ew`) use 3-bit one-hot encoding: `[2]=Red, [1]=Yellow, [0]=Green` (`3'b100` = Red, `3'b010` = Yellow, `3'b001` = Green).
   - All-Red safety state corresponds to `lights_ns == 3'b100` and `lights_ew == 3'b100`.

3. **Single Clock Domain:**
   - All external inputs (`ped_req_a`, `ped_req_b`, `emergency_override`, and later `traffic_density`) are assumed to be synchronous to `clk` (or externally debounced/synchronized before reaching `amtgc_top`).

4. **Pedestrian Phase Placement:**
   - A granted pedestrian phase (`PED_PHASE`) is inserted after an `ALL_RED` clearance interval so vehicular traffic in both NS and EW directions is fully stopped (`3'b100`) before `ped_light` asserts.

5. **Emergency Override Priority:**
   - `emergency_override` has higher priority than normal phase progression, green-wave synchronization, and pedestrian phases, second only to synchronous system reset (`rst`).
