# Task 2: Parameterized RTL Implementation Report — AMTGC

**Project:** Adaptive Multi-Junction Traffic Grid Controller (AMTGC)  
**Standard:** IEEE 1364-2001 (Verilog-2001)  
**Scope:** Task 2 only (`generic_timer`, `junction_controller`, standalone self-checking testbenches). No Task 3+ modules (`amtgc_top`, `ped_arbiter`, green-wave coordinator, or `traffic_density` logic) are included.

---

## 1. Module Descriptions

### 1.1 `rtl/generic_timer.v`
A standalone, reusable, synthesizable parameterized timer decoupled from all FSM logic.
- **Parameter:** `COUNTER_WIDTH` (default `8`).
- **Ports:** `clk` (in), `rst` (in, sync active-high), `start` (in), `count_target[COUNTER_WIDTH-1:0]` (in), `done` (out, 1-cycle pulse).
- **Operation Contract:**
  - On the rising clock edge where `start == 1`:
    - If `count_target == 0` or `1`, `done` asserts on the next rising clock edge (zero-wait / 1-cycle completion, zero underflow risk).
    - If `count_target >= 2`, `counter` initializes to `1` and `active` asserts; `done` asserts for 1 cycle when `counter >= (target_reg - 1)` (`count_target - 1` edges after `start`, so the `start` edge itself is cycle 1).
  - If `start` is asserted while the timer is already counting, it **immediately re-initializes** with the new `count_target` and clears prior progress.
  - Synchronous active-high `rst` clears `counter`, `target_reg`, `active`, and `done`.

### 1.2 `rtl/junction_controller.v`
A parameterized Moore Finite State Machine (FSM) for a 4-way traffic intersection.
- **Parameters:** `GREEN_TIME` (10), `YELLOW_TIME` (3), `RED_TIME` (2), `PED_TIME` (5), `COUNTER_WIDTH` (8).
- **Junction Instantiation Parameters (verified in `tb_junction_controller.v`):**
  - Junction A: `GREEN_TIME=10, YELLOW_TIME=3, RED_TIME=2, PED_TIME=5, COUNTER_WIDTH=8` (`ns_green_enable` tied to `1'b1`).
  - Junction B: `GREEN_TIME=12, YELLOW_TIME=3, RED_TIME=2, PED_TIME=5, COUNTER_WIDTH=8` (`ns_green_enable` controllable for future Task 3 green-wave coordinator).
- **Ports:**
  - Inputs: `clk`, `rst`, `emergency_override`, `ped_grant`, `ns_green_enable`.
  - Outputs: `lights_ns[2:0]`, `lights_ew[2:0]`, `ped_light`, `ped_done`, `ns_green`.
- **Internal Timer Reuse:** Instantiates `generic_timer` (`u_timer`) with named port connections using `timer_start`, `count_target`, and `timer_done`. No duplicate phase counter exists inside the FSM.

---

## 2. Moore FSM States & Encoding

Traffic light encoding: `[2]=RED, [1]=YELLOW, [0]=GREEN` (`3'b100`=RED, `3'b010`=YELLOW, `3'b001`=GREEN).

| State | Code | `lights_ns` | `lights_ew` | `ped_light` | `ns_green` | Next State (normal) |
| :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| `ST_ALL_RED` | `3'd0` | `3'b100` | `3'b100` | `0` | `0` | `ST_PED_PHASE` (if `ped_grant & !ped_serviced`), else `ST_EW_GREEN` / `ST_NS_GREEN` |
| `ST_NS_GREEN` | `3'd1` | `3'b001` | `3'b100` | `0` | `1` | `ST_NS_YELLOW` |
| `ST_NS_YELLOW` | `3'd2` | `3'b010` | `3'b100` | `0` | `0` | `ST_ALL_RED` (`next_is_ew <= 1`) |
| `ST_EW_GREEN` | `3'd3` | `3'b100` | `3'b001` | `0` | `0` | `ST_EW_YELLOW` |
| `ST_EW_YELLOW` | `3'd4` | `3'b100` | `3'b010` | `0` | `0` | `ST_ALL_RED` (`next_is_ew <= 0`) |
| `ST_PED_PHASE` | `3'd5` | `3'b100` | `3'b100` | `1` | `0` | `ST_EW_GREEN` / `ST_NS_GREEN` (or hold `ST_ALL_RED` if `ns_green_enable == 0`) |

- **Emergency Override:** Has highest priority (`if (rst || emergency_override)`). Forces `ST_ALL_RED`, `ped_light = 0`, and resets `u_timer` on the next rising clock edge. On deassertion, FSM restarts safely from `ST_ALL_RED` with freshly initialized timing.
- **Pedestrian Request-Handling Policy:** Any `ped_grant` received during a vehicular Green or Yellow phase (`ST_NS_GREEN`, `ST_NS_YELLOW`, `ST_EW_GREEN`, `ST_EW_YELLOW`) is **deferred** until the controller reaches and completes its mandatory `ST_ALL_RED` clearance interval, guaranteeing zero conflict with moving traffic.
- **Held Pedestrian Grant Protection:** `ped_serviced` prevents re-entering `ST_PED_PHASE` while the same `ped_grant` stays high after `ped_done` pulses.
- **Green-Wave Gating (`ns_green_enable`):** When `ST_ALL_RED` (or `ST_PED_PHASE`) completes with `next_is_ew == 0` and `ns_green_enable == 0`, `all_red_done_held` preserves `ST_ALL_RED` clearance and enters `ST_NS_GREEN` immediately once `ns_green_enable` asserts. Note that `EW_GREEN` is still permitted when `next_is_ew == 1` even if `ns_green_enable == 0`.

---

## 3. Simulation Methodology & Test Coverage

### `tb/tb_generic_timer.v`
Tests `COUNTER_WIDTH` = `4`, `8`, and `12` simultaneously with self-checking `report_check` pass/fail reporting and VCD dump to `sim/waveforms/timer_waveform.vcd`:
- T01: Synchronous reset clears `done`
- T02–T04: Targets `3`, `5`, `10` exact completion timing
- T05: Zero target (`count_target == 0`) immediate next-edge completion
- T06: Reset during active counting cancels prior run cleanly
- T07: Consecutive timer runs (`4` then `2`)
- T08: `start` asserted mid-count restarts cleanly with new target (`3`)
- T09: `done` pulse width is strictly 1 clock cycle
- T10: Counter boundary (`target = 15` on 4-bit timer) without overflow

### `tb/tb_junction_controller.v`
Instantiates Junction A (`GREEN_TIME=10`) and Junction B (`GREEN_TIME=12`), runs continuous safety monitors, and dumps VCD to `sim/waveforms/junction_waveform.vcd`:
- T01: Initial synchronous reset to `ALL_RED`
- T02–T08: Full cycle durations (`NS_GREEN=10/12`, `NS_YELLOW=3`, `EW_GREEN=10`, `EW_YELLOW=3`, mandatory `ALL_RED`)
- T09–T13: Pedestrian grants during `NS_GREEN`, `EW_GREEN`, `NS_YELLOW`; `PED_TIME=5`; single `ped_done` pulse; held `ped_grant` not re-serviced
- T14–T17: Emergency override during `NS_GREEN`, `EW_YELLOW`, `PED_PHASE` (1-cycle All-Red response) and clean recovery
- T18: Synchronous reset during active operation
- T19: Junction B `ns_green_enable` gating
- T20: Continuous safety invariant monitor (no NS/EW conflict, valid one-hot encoding, no missing All-Red, `ped_light` only in `ST_PED_PHASE`, no illegal FSM state)

---

## 4. Actual Simulation Results

Executed locally using **Icarus Verilog** (`C:\iverilog\bin\iverilog.exe`, `-g2001 -Wall`):

| Testbench | Command | Passed | Failed | Waveform File |
| :--- | :--- | :---: | :---: | :--- |
| `tb_generic_timer` | `iverilog -g2001 -Wall -o sim/timer_test rtl/generic_timer.v tb/tb_generic_timer.v && vvp sim/timer_test` | **18** | **0** | `sim/waveforms/timer_waveform.vcd` (11,676 bytes) |
| `tb_junction_controller` | `iverilog -g2001 -Wall -o sim/junction_test rtl/generic_timer.v rtl/junction_controller.v tb/tb_junction_controller.v && vvp sim/junction_test` | **19** | **0** | `sim/waveforms/junction_waveform.vcd` (28,428 bytes) |

### Testbench Issue Found & Fixed During Verification
On the first run of `tb_junction_controller`, `T12b`, `T10`, and `T11` reported `ped_done_cnt_a == 0` because the synchronous `always @(posedge clk)` monitor sampled `ped_done_a` one clock edge after `wait (ped_done_a == 1'b1)` released (no RTL bug). Waiting one additional `@(posedge clk)` before checking `ped_done_cnt_a` fixed all three checks (`PASSED = 19, FAILED = 0`, zero safety invariant errors).

### Compiler Notes
`-Wall` emits only the harmless warning `Some modules have no timescale` for `rtl/generic_timer.v` and `rtl/junction_controller.v` (testbenches define `` `timescale 1ns/1ps ``).

### How to Re-Run
```bash
iverilog -g2001 -Wall -o sim/timer_test rtl/generic_timer.v tb/tb_generic_timer.v && vvp sim/timer_test
iverilog -g2001 -Wall -o sim/junction_test rtl/generic_timer.v rtl/junction_controller.v tb/tb_junction_controller.v && vvp sim/junction_test
```
Or in ModelSim/QuestaSim:
```tcl
vsim -do sim/run_task2.do
```

---

## 5. Known Limitations
- Multi-junction green-wave coordination (`amtgc_top`, `ped_arbiter`, green-wave coordinator) belongs to Task 3.
- ModelSim/QuestaSim script (`sim/run_task2.do`) is provided and ready, though verified locally with Icarus Verilog (`iverilog` / `vvp`).
