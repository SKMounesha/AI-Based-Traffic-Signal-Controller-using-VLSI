//==============================================================================
// Testbench   : tb_amtgc_stress
// Project     : Adaptive Multi-Junction Traffic Grid Controller (AMTGC)
// Task        : Task 5 - Unified Self-Checking Verification, 100+ Pedestrian
//                        Fairness Stress & Constrained-Random Testing
// Standard    : IEEE 1364-2001 (Verilog-2001)
//==============================================================================

`timescale 1ns/1ps

module tb_amtgc_stress;

    localparam [2:0] LIGHT_RED    = 3'b100;
    localparam [2:0] LIGHT_YELLOW = 3'b010;
    localparam [2:0] LIGHT_GREEN  = 3'b001;

    localparam [2:0] ST_PED_PHASE = 3'd5;

    localparam [1:0] LEVEL_LOW    = 2'b00;
    localparam [1:0] LEVEL_MEDIUM = 2'b01;
    localparam [1:0] LEVEL_HIGH   = 2'b10;

    localparam MIN_GREEN_TIME = 4;
    localparam MAX_GREEN_TIME = 20;
    localparam GW_OFFSET      = 4;
    localparam SEED_INIT      = 32'h5A5A2026;

    reg        clk;
    reg        rst;
    reg        emergency_override;
    reg        ped_req_a;
    reg        ped_req_b;
    reg        vehicle_pulse_a;
    reg        vehicle_pulse_b;
    reg        measurement_enable;
    reg        adaptive_en;

    wire [2:0] lights_ns_a;
    wire [2:0] lights_ew_a;
    wire       ped_light_a;
    wire [2:0] lights_ns_b;
    wire [2:0] lights_ew_b;
    wire       ped_light_b;
    wire [3:0] density_count_a;
    wire [3:0] density_count_b;
    wire [1:0] density_level_a;
    wire [1:0] density_level_b;
    wire [7:0] adaptive_green_time_a;
    wire [7:0] adaptive_green_time_b;

    integer seed;
    integer cyc;
    integer pass_count;
    integer fail_count;
    integer safety_errors;
    integer cycle_cnt;

    // Fairness metrics (Phase 1: 100+ completed pedestrian transactions)
    integer fair_active;
    integer fair_accepted_a;
    integer fair_accepted_b;
    integer fair_completed_a;
    integer fair_completed_b;
    integer fair_alt_violations;
    integer fair_emg_interrupts;
    integer fair_last_served;   // 0=none, 1=A, 2=B
    integer fair_wait_a;
    integer fair_wait_b;
    integer fair_max_wait_a;
    integer fair_max_wait_b;

    // Functional coverage counters
    integer cov_low_density;
    integer cov_med_density;
    integer cov_high_density;
    integer cov_invalid_density;
    integer cov_adaptive_on;
    integer cov_adaptive_off;
    integer cov_min_clamp;
    integer cov_max_clamp;
    integer cov_ped_req_a;
    integer cov_ped_req_b;
    integer cov_ped_simul;
    integer cov_ped_grant_a;
    integer cov_ped_grant_b;
    integer cov_emg_act;
    integer cov_emg_rec;
    integer cov_mid_reset;
    integer cov_gw_en_high;
    integer cov_gw_en_low;

    reg monitors_en;
    reg prev_pg_a, prev_pg_b;
    reg prev_pd_a, prev_pd_b;
    reg prev_emg;
    reg prev_req_a, prev_req_b;
    integer rval;
    integer random_cycles;

    amtgc_adaptive_top #(
        .COUNTER_WIDTH   (8),
        .COUNT_WIDTH     (4),
        .WINDOW_CYCLES   (16),
        .LOW_THRESHOLD   (4),
        .HIGH_THRESHOLD  (10),
        .MIN_GREEN_TIME  (MIN_GREEN_TIME),
        .BASE_GREEN_TIME (10),
        .MAX_GREEN_TIME  (MAX_GREEN_TIME),
        .LOW_GREEN_TIME  (6),
        .HIGH_GREEN_TIME (16),
        .GW_OFFSET       (GW_OFFSET),
        .GREEN_TIME_A    (10),
        .YELLOW_TIME_A   (3),
        .RED_TIME_A      (2),
        .PED_TIME_A      (5),
        .GREEN_TIME_B    (12),
        .YELLOW_TIME_B   (3),
        .RED_TIME_B      (2),
        .PED_TIME_B      (5)
    ) dut (
        .clk                   (clk),
        .rst                   (rst),
        .emergency_override    (emergency_override),
        .ped_req_a             (ped_req_a),
        .ped_req_b             (ped_req_b),
        .vehicle_pulse_a       (vehicle_pulse_a),
        .vehicle_pulse_b       (vehicle_pulse_b),
        .measurement_enable    (measurement_enable),
        .adaptive_en           (adaptive_en),
        .lights_ns_a           (lights_ns_a),
        .lights_ew_a           (lights_ew_a),
        .ped_light_a           (ped_light_a),
        .lights_ns_b           (lights_ns_b),
        .lights_ew_b           (lights_ew_b),
        .ped_light_b           (ped_light_b),
        .density_count_a       (density_count_a),
        .density_count_b       (density_count_b),
        .density_level_a       (density_level_a),
        .density_level_b       (density_level_b),
        .adaptive_green_time_a (adaptive_green_time_a),
        .adaptive_green_time_b (adaptive_green_time_b)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task report_check;
        input            cond;
        input [8*76-1:0] name;
        begin
            if (cond) begin
                $display("[PASS] %0s", name);
                pass_count = pass_count + 1;
            end else begin
                $display("[FAIL] %0s (at time %0t)", name, $time);
                fail_count = fail_count + 1;
            end
        end
    endtask

    // Continuous safety invariant, fairness, and coverage monitor
    always @(posedge clk) begin
        cycle_cnt <= cycle_cnt + 1;

        if (monitors_en && !rst) begin
            // 1. Traffic signal safety invariants
            if ((lights_ns_a != LIGHT_RED) && (lights_ew_a != LIGHT_RED)) begin
                $display("[SAFETY FAIL] Junc A NS/EW conflict at %0t", $time);
                safety_errors = safety_errors + 1;
            end
            if ((lights_ns_b != LIGHT_RED) && (lights_ew_b != LIGHT_RED)) begin
                $display("[SAFETY FAIL] Junc B NS/EW conflict at %0t", $time);
                safety_errors = safety_errors + 1;
            end
            if ((lights_ns_a != LIGHT_RED && lights_ns_a != LIGHT_YELLOW && lights_ns_a != LIGHT_GREEN) ||
                (lights_ew_a != LIGHT_RED && lights_ew_a != LIGHT_YELLOW && lights_ew_a != LIGHT_GREEN) ||
                (lights_ns_b != LIGHT_RED && lights_ns_b != LIGHT_YELLOW && lights_ns_b != LIGHT_GREEN) ||
                (lights_ew_b != LIGHT_RED && lights_ew_b != LIGHT_YELLOW && lights_ew_b != LIGHT_GREEN)) begin
                $display("[SAFETY FAIL] Illegal light encoding at %0t", $time);
                safety_errors = safety_errors + 1;
            end
            if ((^lights_ns_a === 1'bx) || (^lights_ew_a === 1'bx) ||
                (^lights_ns_b === 1'bx) || (^lights_ew_b === 1'bx) ||
                (ped_light_a === 1'bx)  || (ped_light_b === 1'bx)) begin
                $display("[SAFETY FAIL] X/Z detected on traffic outputs at %0t", $time);
                safety_errors = safety_errors + 1;
            end
            if (dut.u_junction_a.state > ST_PED_PHASE || dut.u_junction_b.state > ST_PED_PHASE) begin
                $display("[SAFETY FAIL] Illegal FSM state at %0t", $time);
                safety_errors = safety_errors + 1;
            end

            // 2. Pedestrian safety invariants
            if (dut.ped_grant_a && dut.ped_grant_b) begin
                $display("[SAFETY FAIL] Simultaneous ped grants at %0t", $time);
                safety_errors = safety_errors + 1;
            end
            if (ped_light_a && (lights_ns_a != LIGHT_RED || lights_ew_a != LIGHT_RED)) begin
                $display("[SAFETY FAIL] ped_light_a active outside All-Red at %0t", $time);
                safety_errors = safety_errors + 1;
            end
            if (ped_light_b && (lights_ns_b != LIGHT_RED || lights_ew_b != LIGHT_RED)) begin
                $display("[SAFETY FAIL] ped_light_b active outside All-Red at %0t", $time);
                safety_errors = safety_errors + 1;
            end

            // 3. Adaptive green bounds check
            if (adaptive_green_time_a < MIN_GREEN_TIME || adaptive_green_time_a > MAX_GREEN_TIME ||
                adaptive_green_time_b < MIN_GREEN_TIME || adaptive_green_time_b > MAX_GREEN_TIME) begin
                $display("[SAFETY FAIL] Adaptive green time out of bounds at %0t", $time);
                safety_errors = safety_errors + 1;
            end

            // 4. Phase 1 Fairness metric accounting
            if (fair_active) begin
                if (dut.ped_grant_a && !prev_pg_a) begin
                    fair_accepted_a = fair_accepted_a + 1;
                    if (fair_last_served == 1) fair_alt_violations = fair_alt_violations + 1;
                    if (fair_wait_a > fair_max_wait_a) fair_max_wait_a = fair_wait_a;
                    fair_wait_a = 0;
                end else if (ped_req_a && !dut.ped_grant_a) begin
                    fair_wait_a = fair_wait_a + 1;
                end

                if (dut.ped_grant_b && !prev_pg_b) begin
                    fair_accepted_b = fair_accepted_b + 1;
                    if (fair_last_served == 2) fair_alt_violations = fair_alt_violations + 1;
                    if (fair_wait_b > fair_max_wait_b) fair_max_wait_b = fair_wait_b;
                    fair_wait_b = 0;
                end else if (ped_req_b && !dut.ped_grant_b) begin
                    fair_wait_b = fair_wait_b + 1;
                end

                if (dut.ped_done_a && !prev_pd_a) begin
                    fair_completed_a = fair_completed_a + 1;
                    fair_last_served = 1;
                end
                if (dut.ped_done_b && !prev_pd_b) begin
                    fair_completed_b = fair_completed_b + 1;
                    fair_last_served = 2;
                end
                if (emergency_override && !prev_emg) begin
                    fair_emg_interrupts = fair_emg_interrupts + 1;
                end
            end

            // 5. Functional coverage counters
            if (density_level_a == LEVEL_LOW    || density_level_b == LEVEL_LOW)    cov_low_density  = cov_low_density + 1;
            if (density_level_a == LEVEL_MEDIUM || density_level_b == LEVEL_MEDIUM) cov_med_density  = cov_med_density + 1;
            if (density_level_a == LEVEL_HIGH   || density_level_b == LEVEL_HIGH)   cov_high_density = cov_high_density + 1;
            if (density_level_a == 2'b11        || density_level_b == 2'b11)        cov_invalid_density = cov_invalid_density + 1;
            if (adaptive_en)  cov_adaptive_on  = cov_adaptive_on + 1;
            else              cov_adaptive_off = cov_adaptive_off + 1;
            if (adaptive_green_time_a == MIN_GREEN_TIME || adaptive_green_time_b == MIN_GREEN_TIME) cov_min_clamp = cov_min_clamp + 1;
            if (adaptive_green_time_a == MAX_GREEN_TIME || adaptive_green_time_b == MAX_GREEN_TIME) cov_max_clamp = cov_max_clamp + 1;
            if (ped_req_a && !prev_req_a) cov_ped_req_a = cov_ped_req_a + 1;
            if (ped_req_b && !prev_req_b) cov_ped_req_b = cov_ped_req_b + 1;
            if (ped_req_a && ped_req_b)   cov_ped_simul = cov_ped_simul + 1;
            if (dut.ped_grant_a && !prev_pg_a) cov_ped_grant_a = cov_ped_grant_a + 1;
            if (dut.ped_grant_b && !prev_pg_b) cov_ped_grant_b = cov_ped_grant_b + 1;
            if (emergency_override && !prev_emg) cov_emg_act = cov_emg_act + 1;
            if (!emergency_override && prev_emg) cov_emg_rec = cov_emg_rec + 1;
            if (dut.jb_green_en) cov_gw_en_high = cov_gw_en_high + 1;
            else                 cov_gw_en_low  = cov_gw_en_low + 1;
        end

        prev_pg_a  <= dut.ped_grant_a;
        prev_pg_b  <= dut.ped_grant_b;
        prev_pd_a  <= dut.ped_done_a;
        prev_pd_b  <= dut.ped_done_b;
        prev_emg   <= emergency_override;
        prev_req_a <= ped_req_a;
        prev_req_b <= ped_req_b;
    end

    initial begin
        $dumpfile("sim/waveforms/amtgc_stress_waveform.vcd");
        $dumpvars(0, tb_amtgc_stress);

        seed                = SEED_INIT;
        pass_count          = 0;
        fail_count          = 0;
        safety_errors       = 0;
        cycle_cnt           = 0;
        monitors_en         = 1'b0;

        fair_active         = 0;
        fair_accepted_a     = 0;
        fair_accepted_b     = 0;
        fair_completed_a    = 0;
        fair_completed_b    = 0;
        fair_alt_violations = 0;
        fair_emg_interrupts = 0;
        fair_last_served    = 0;
        fair_wait_a         = 0;
        fair_wait_b         = 0;
        fair_max_wait_a     = 0;
        fair_max_wait_b     = 0;

        cov_low_density     = 0;
        cov_med_density     = 0;
        cov_high_density    = 0;
        cov_invalid_density = 0;
        cov_adaptive_on     = 0;
        cov_adaptive_off    = 0;
        cov_min_clamp       = 0;
        cov_max_clamp       = 0;
        cov_ped_req_a       = 0;
        cov_ped_req_b       = 0;
        cov_ped_simul       = 0;
        cov_ped_grant_a     = 0;
        cov_ped_grant_b     = 0;
        cov_emg_act         = 0;
        cov_emg_rec         = 0;
        cov_mid_reset       = 0;
        cov_gw_en_high      = 0;
        cov_gw_en_low       = 0;

        prev_pg_a  = 0; prev_pg_b  = 0;
        prev_pd_a  = 0; prev_pd_b  = 0;
        prev_emg   = 0;
        prev_req_a = 0; prev_req_b = 0;

        rst                = 1'b1;
        emergency_override = 1'b0;
        ped_req_a          = 1'b0;
        ped_req_b          = 1'b0;
        vehicle_pulse_a    = 1'b0;
        vehicle_pulse_b    = 1'b0;
        measurement_enable = 1'b0;
        adaptive_en        = 1'b1;

        $display("[INFO] Random Seed: 0x%08h", seed);

        // Initial reset
        repeat (3) @(posedge clk);
        @(negedge clk);
        rst                = 1'b0;
        measurement_enable = 1'b1;
        monitors_en        = 1'b1;

        //======================================================================
        // PHASE 1: 100+ Completed Pedestrian Fairness Stress Test
        //======================================================================
        $display("[PHASE 1] Starting 100+ pedestrian service fairness stress test...");
        fair_active = 1;
        @(negedge clk);
        ped_req_a = 1'b1;
        ped_req_b = 1'b1;

        while ((fair_completed_a + fair_completed_b) < 104) begin
            @(negedge clk);
            // Alternate randomized vehicle arrival rates to hit LOW/MED/HIGH too
            rval = $random(seed);
            vehicle_pulse_a = ((rval & 32'h3) == 32'h0);
            vehicle_pulse_b = (((rval >> 2) & 32'h3) == 32'h0);
            @(posedge clk);
        end

        @(negedge clk);
        ped_req_a   = 1'b0;
        ped_req_b   = 1'b0;
        fair_active = 0;

        $display("[FAIRNESS] Accepted A=%0d, B=%0d | Completed A=%0d, B=%0d | Total=%0d",
                 fair_accepted_a, fair_accepted_b, fair_completed_a, fair_completed_b,
                 fair_completed_a + fair_completed_b);
        $display("[FAIRNESS] Alt Violations=%0d | MaxWait A=%0d cyc, B=%0d cyc | Emg Interrupts=%0d",
                 fair_alt_violations, fair_max_wait_a, fair_max_wait_b, fair_emg_interrupts);

        report_check((fair_completed_a + fair_completed_b) >= 100,
                     "S01: Completed >= 100 pedestrian service transactions");
        report_check(fair_alt_violations == 0 && (fair_completed_a >= 45) && (fair_completed_b >= 45),
                     "S02: Round-robin fairness maintained (0 alt violations, balanced A/B)");

        //======================================================================
        // PHASE 2: Constrained-Random Stress Test (2000 cycles)
        //======================================================================
        random_cycles = 2000;
        $display("[PHASE 2] Running %0d constrained-random stress cycles...", random_cycles);
        for (cyc = 0; cyc < random_cycles; cyc = cyc + 1) begin
            @(negedge clk);
            rval = $random(seed);

            // Vehicle arrival pulses (~50% duty for rich LOW/MED/HIGH mix)
            vehicle_pulse_a    = rval[0];
            vehicle_pulse_b    = rval[1];

            // Pedestrian requests (~10% per cycle)
            ped_req_a          = ((rval[7:4] == 4'hA));
            ped_req_b          = ((rval[11:8] == 4'h5));

            // Adaptive & measurement enables (mostly on, occasionally toggled off)
            adaptive_en        = (rval[15:12] != 4'h0);
            measurement_enable = (rval[19:16] != 4'h0);

            // Emergency override bursts (~1% trigger, cleared next cycle)
            if (rval[27:20] == 8'hFF) begin
                emergency_override = 1'b1;
            end else if (emergency_override && rval[28]) begin
                emergency_override = 1'b0;
            end else if (cyc % 40 == 0) begin
                emergency_override = 1'b0;
            end

            // Rare mid-operation synchronous reset
            if (cyc == 500 || cyc == 1250) begin
                rst = 1'b1;
                cov_mid_reset = cov_mid_reset + 1;
            end else begin
                rst = 1'b0;
            end

            @(posedge clk);
        end

        // Clean recovery check at end of stress
        @(negedge clk);
        rst                = 1'b0;
        emergency_override = 1'b0;
        ped_req_a          = 1'b0;
        ped_req_b          = 1'b0;
        repeat (5) @(posedge clk); #1;

        report_check(safety_errors == 0,
                     "S03: Zero safety, conflict, X/Z, or bounds errors across full stress run");
        report_check(cov_low_density > 0 && cov_med_density > 0 && cov_high_density > 0,
                     "S04: All 3 valid density levels (LOW, MEDIUM, HIGH) exercised");
        report_check(cov_emg_act > 0 && cov_emg_rec > 0 && cov_mid_reset >= 2,
                     "S05: Emergency activation/recovery and mid-op resets exercised");

        //======================================================================
        // Functional Coverage Report
        //======================================================================
        $display("-------------------- COVERAGE COUNTERS --------------------");
        $display("  LOW density cycles       : %0d", cov_low_density);
        $display("  MEDIUM density cycles    : %0d", cov_med_density);
        $display("  HIGH density cycles      : %0d", cov_high_density);
        $display("  INVALID density cycles   : %0d (unreached in normal top-level)", cov_invalid_density);
        $display("  Adaptive ENABLED cycles  : %0d", cov_adaptive_on);
        $display("  Adaptive DISABLED cycles : %0d", cov_adaptive_off);
        $display("  MIN green clamp cycles   : %0d (tested in unit TB)", cov_min_clamp);
        $display("  MAX green clamp cycles   : %0d (tested in unit TB)", cov_max_clamp);
        $display("  Ped req A edges          : %0d", cov_ped_req_a);
        $display("  Ped req B edges          : %0d", cov_ped_req_b);
        $display("  Simultaneous ped cycles  : %0d", cov_ped_simul);
        $display("  Ped grants A             : %0d", cov_ped_grant_a);
        $display("  Ped grants B             : %0d", cov_ped_grant_b);
        $display("  Emergency activations    : %0d", cov_emg_act);
        $display("  Emergency recoveries     : %0d", cov_emg_rec);
        $display("  Mid-operation resets     : %0d", cov_mid_reset);
        $display("  Green-wave en=1 cycles   : %0d", cov_gw_en_high);
        $display("  Green-wave en=0 cycles   : %0d", cov_gw_en_low);
        $display("-----------------------------------------------------------");

        $display("============================================================");
        $display("tb_amtgc_stress SUMMARY: PASSED = %0d, FAILED = %0d (safety_errors=%0d)",
                 pass_count, fail_count, safety_errors);
        $display("============================================================");
        if (fail_count != 0 || safety_errors != 0) $fatal(1, "tb_amtgc_stress FAILED");
        $finish;
    end

endmodule
