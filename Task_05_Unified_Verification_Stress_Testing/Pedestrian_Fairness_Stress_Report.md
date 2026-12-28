# Pedestrian Fairness Stress Report — AMTGC (Task 5)

**Testbench:** `tb/tb_amtgc_stress.v` (Phase 1)  
**DUT:** `amtgc_adaptive_top` (`u_ped_arbiter` + `u_junction_a` + `u_junction_b`)  
**Random Seed:** `0x5A5A2026`

---

## 1. Methodology
Both `ped_req_a` and `ped_req_b` were held asserted continuously while randomized vehicle arrival pulses varied traffic density (`LOW` / `MEDIUM` / `HIGH`) until at least **100 completed pedestrian service transactions** were observed. Per the existing `ped_arbiter` design:
- Repeated requests while a junction already has a pending or active grant are **coalesced** into its 1-bit pending flag (not queued as separate transactions).
- A transaction is counted as **accepted** on the rising edge of `ped_grant_*` and **completed** on the rising edge of `ped_done_*`.

---

## 2. Measured Fairness Results (104 Completed Transactions)

| Metric | Junction A | Junction B | Total / Result |
| :--- | :---: | :---: | :---: |
| Accepted grants (`ped_grant` rising edges) | **52** | **52** | **104** |
| Completed services (`ped_done` rising edges) | **52** | **52** | **104** |
| Alternation violations | — | — | **0** |
| Maximum observed waiting time (cycles) | **22 cycles** | **24 cycles** | Bounded |
| Emergency-related interruptions (Phase 1) | — | — | **0** |
| Unexplained starvation | — | — | **None** |
| Simultaneous grants (`ped_grant_a && ped_grant_b`) | — | — | **0** |

---

## 3. Operating Assumptions & Limitations
- Bounded waiting assumes `emergency_override` and `rst` are not held active indefinitely.
- These results provide **simulation-based fairness evidence** across 104 back-to-back simultaneous service transactions under the existing 2-way round-robin arbiter semantics, rather than a formal mathematical proof.
